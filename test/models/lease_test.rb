require "test_helper"

class LeaseTest < ActiveSupport::TestCase
  setup do
    Ruleset.create!(country: "CZ", name: "Czechia", currency: "CZK", default_locale: "cs")
    @property = Property.create!(name: "Main St 5")
    @unit = Unit.create!(property: @property, name: "2A")
    @tenant = Party.create!(name: "Jan Novák", roles: [ "tenant" ])
  end

  def lease(attrs = {})
    Lease.create!({ property: @property, unit: @unit, tenant: @tenant, start_date: Date.new(2026, 1, 1),
                    monthly_rent: 20_000, service_charges: 3_000, due_day: 5 }.merge(attrs))
  end

  test "charges are generated for every month up to today" do
    l = lease
    RentChargeGenerator.sync(l, Date.new(2026, 3, 15))
    charges = l.rent_charges.order(:period_on)
    assert_equal [ Date.new(2026, 1, 1), Date.new(2026, 2, 1), Date.new(2026, 3, 1) ], charges.map(&:period_on)
    assert_equal Date.new(2026, 2, 5), charges.second.due_on
    assert_equal 23_000, charges.first.total
  end

  test "first and last month are pro-rated" do
    l = lease(start_date: Date.new(2026, 1, 16), end_date: Date.new(2026, 2, 14), monthly_rent: 31_000, service_charges: 0)
    RentChargeGenerator.sync(l, Date.new(2026, 6, 1))
    january, february = l.rent_charges.order(:period_on).to_a
    assert_equal 16_000, january.rent_amount # 16 of 31 days
    assert_equal 15_500, february.rent_amount # 14 of 28 days
  end

  test "running the generator twice does not duplicate charges" do
    l = lease
    2.times { RentChargeGenerator.sync(l, Date.new(2026, 3, 15)) }
    assert_equal 3, l.rent_charges.count
  end

  test "fixed percentage indexation creates a rent change after twelve months" do
    l = lease(indexation_type: "fixed_percent", indexation_percent: 5, indexation_month: 1)
    RentChargeGenerator.sync(l, Date.new(2027, 3, 1))
    assert_equal 1, l.rent_adjustments.count
    assert_equal Date.new(2027, 1, 1), l.rent_adjustments.first.effective_on
    assert_equal 21_000, l.rent_on(Date.new(2027, 2, 10))
    assert_equal 20_000, l.rent_on(Date.new(2026, 12, 10))
    assert_equal 21_000, l.rent_charges.find_by(period_on: Date.new(2027, 2, 1)).rent_amount
  end

  test "next indexation date for inflation-based leases" do
    l = lease(indexation_type: "cpi", indexation_month: 4)
    assert_equal Date.new(2027, 4, 1), l.first_indexation_date
    assert_equal Date.new(2027, 4, 1), l.next_indexation_on(Date.new(2026, 12, 22))
  end

  test "bank payments are matched by variable symbol and applied to the oldest charge first" do
    l = lease(variable_symbol: "0012345")
    RentChargeGenerator.sync(l, Date.new(2026, 3, 15))
    txn = BankTransaction.create!(external_id: "t1", booked_on: Date.new(2026, 3, 6), amount: 30_000,
                                  variable_symbol: "12345", counterparty_account: "123/0300")
    PaymentMatcher.call(txn)

    assert_equal "matched", txn.reload.status
    assert_equal l, txn.matched_lease
    january, february, = l.rent_charges.order(:period_on).to_a
    assert_equal "paid", january.status(Date.new(2026, 3, 6))
    assert_equal 7_000, february.paid_total
    assert_equal 0, txn.unallocated
  end

  test "unknown payer stays unmatched" do
    lease(variable_symbol: "111")
    txn = BankTransaction.create!(external_id: "t2", booked_on: Date.new(2026, 3, 6), amount: 5_000, variable_symbol: "999")
    PaymentMatcher.call(txn)
    assert_equal "unmatched", txn.reload.status
  end

  test "tenant account is used when there is no variable symbol" do
    l = lease(tenant_account: "000000-1234567/0800")
    RentChargeGenerator.sync(l, Date.new(2026, 1, 20))
    txn = BankTransaction.create!(external_id: "t3", booked_on: Date.new(2026, 1, 3), amount: 23_000,
                                  counterparty_account: "1234567/0800")
    # normalization drops leading zeros only, so a prefixed account does not match a bare one
    PaymentMatcher.call(txn)
    assert_equal "unmatched", txn.reload.status
    txn2 = BankTransaction.create!(external_id: "t4", booked_on: Date.new(2026, 1, 3), amount: 23_000,
                                   counterparty_account: "000000-1234567/0800")
    PaymentMatcher.call(txn2)
    assert_equal "matched", txn2.reload.status
  end

  test "money that arrives before the charge exists is applied later" do
    l = lease(variable_symbol: "777")
    RentChargeGenerator.sync(l, Date.new(2026, 1, 20))
    txn = BankTransaction.create!(external_id: "t5", booked_on: Date.new(2026, 1, 3), amount: 46_000, variable_symbol: "777")
    PaymentMatcher.call(txn)
    assert_equal 23_000, txn.reload.unallocated

    RentChargeGenerator.sync(l, Date.new(2026, 2, 10))
    assert_equal 0, txn.reload.unallocated
  end

  test "overdue charges show up as arrears" do
    l = lease
    RentChargeGenerator.sync(l, Date.new(2026, 1, 20))
    assert_equal 23_000, l.arrears(Date.new(2026, 1, 20)) # due on the 5th, nothing paid
  end

  test "rent income feeds the ROI calculator from the lease, not from manual entries" do
    @property.update!(purchase_price: 5_000_000)
    l = lease(monthly_rent: 20_000, service_charges: 3_000)
    RentChargeGenerator.sync(l, Date.new(2026, 12, 31))
    calc = RoiCalculator.new(@property.reload, Date.new(2026, 12, 31))
    assert_equal 240_000, calc.ttm_rent # service charges are not income
    assert_equal 240_000, calc.contracted_annual_rent
    assert_equal :contracts, calc.income_source
  end

  test "sync_all leaves up-to-date leases alone and syncs those missing a month" do
    l = lease
    RentChargeGenerator.sync(l, Date.new(2026, 3, 15))
    february = l.rent_charges.find_by(period_on: Date.new(2026, 2, 1))
    february.update_columns(rent_amount: 1)

    RentChargeGenerator.sync_all(Date.new(2026, 3, 20)) # same three months: nothing to do
    assert_equal 1, february.reload.rent_amount

    RentChargeGenerator.sync_all(Date.new(2026, 4, 2)) # April is new: the lease is synced
    assert_equal 4, l.rent_charges.count
    assert_equal 20_000, february.reload.rent_amount

    february.update_columns(rent_amount: 1)
    RentChargeGenerator.sync_all(Date.new(2026, 4, 2), force: true)
    assert_equal 20_000, february.reload.rent_amount
  end

  test "a calculator asks the database for each figure only once" do
    lease
    RentChargeGenerator.sync(Lease.last, Date.new(2026, 12, 31))
    calc = RoiCalculator.new(@property.reload, Date.new(2026, 12, 31))
    calc.ttm_noi
    calc.invested
    queries = []
    counter = ->(*, payload) { queries << payload[:sql] unless payload[:name] == "SCHEMA" || payload[:cached] }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") do
      3.times { calc.ttm_income; calc.ttm_operating_expenses; calc.invested }
    end
    assert_empty queries
  end
end
