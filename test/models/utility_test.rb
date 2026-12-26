require "test_helper"

class UtilityTest < ActiveSupport::TestCase
  setup do
    Ruleset.create!(country: "CZ", name: "Czechia", currency: "CZK", default_locale: "cs")
    @property = Property.create!(name: "Main St 5", purchase_price: 5_000_000)
    @supplier = Party.create!(name: "ČEZ", kind: "company", roles: [ "other" ])
    @contract = UtilityContract.create!(property: @property, supplier: @supplier, service_type: "electricity",
                                        start_date: Date.new(2026, 1, 1), monthly_advance: 1_000)
  end

  def calc(from, to) = UtilityCosts.new(@contract.reload).between(from, to)

  test "without bills the cost is estimated from the advances" do
    result = calc(Date.new(2026, 1, 1), Date.new(2026, 12, 31))
    assert_equal 12_000, result.advances
    assert_equal 12_000, result.cost
    assert result.estimated?
  end

  test "a yearly bill replaces the estimate and shows the difference" do
    UtilityBill.create!(utility_contract: @contract, period_start: Date.new(2026, 1, 1), period_end: Date.new(2026, 12, 31), amount: 15_000)
    result = calc(Date.new(2026, 1, 1), Date.new(2026, 12, 31))
    assert_equal 12_000, result.advances
    assert_in_delta 15_000, result.cost, 0.01
    assert_not result.estimated?
    assert_in_delta(-3_000, result.difference, 0.01)
  end

  test "advances paid on a bill default to the contract's advances and balance is advances minus cost" do
    bill = UtilityBill.create!(utility_contract: @contract, period_start: Date.new(2026, 1, 1), period_end: Date.new(2026, 12, 31), amount: 9_500)
    assert_equal 12_000, bill.advances_paid
    assert_equal 2_500, bill.balance # refund due to you
  end

  test "advance changes apply from their month and months are pro-rated at contract start" do
    UtilityAdvanceChange.create!(utility_contract: @contract, effective_on: Date.new(2026, 7, 15), monthly_amount: 1_500)
    assert_equal 1_000, @contract.advance_on(Date.new(2026, 6, 30))
    assert_equal 1_500, @contract.advance_on(Date.new(2026, 7, 1))
    assert_equal 6 * 1_000 + 6 * 1_500, calc(Date.new(2026, 1, 1), Date.new(2026, 12, 31)).advances

    late = UtilityContract.create!(property: @property, supplier: @supplier, service_type: "gas",
                                   start_date: Date.new(2026, 1, 16), monthly_advance: 3_100)
    assert_equal 1_600, UtilityCosts.new(late).between(Date.new(2026, 1, 1), Date.new(2026, 1, 31)).advances # 16 of 31 days
  end

  test "overlapping bills are refused" do
    UtilityBill.create!(utility_contract: @contract, period_start: Date.new(2026, 1, 1), period_end: Date.new(2026, 12, 31), amount: 1)
    other = UtilityBill.new(utility_contract: @contract, period_start: Date.new(2026, 12, 1), period_end: Date.new(2027, 11, 30), amount: 1)
    assert_not other.valid?
  end

  test "partly billed range mixes bill and estimate" do
    UtilityBill.create!(utility_contract: @contract, period_start: Date.new(2026, 1, 1), period_end: Date.new(2026, 6, 30), amount: 9_000)
    result = calc(Date.new(2026, 1, 1), Date.new(2026, 12, 31))
    assert_in_delta 15_000, result.cost, 0.01 # 9,000 billed + 6 x 1,000 estimated
    assert_equal 184, result.estimated_days
  end

  test "overview nets tenants' service advances against the cost" do
    tenant = Party.create!(name: "Jan Novák", roles: [ "tenant" ])
    lease = Lease.create!(property: @property, tenant: tenant, start_date: Date.new(2026, 1, 1),
                          monthly_rent: 20_000, service_charges: 1_200, due_day: 5)
    RentChargeGenerator.sync(lease, Date.new(2026, 12, 31))
    overview = UtilityOverview.new(@property, Date.new(2026, 1, 1)..Date.new(2026, 12, 31))
    assert_equal 14_400, overview.tenant_advances
    assert_equal 12_000, overview.total_cost
    assert_equal(-2_400, overview.net_owner_cost)

    @contract.update!(rechargeable: false)
    assert_equal 12_000, UtilityOverview.new(@property, Date.new(2026, 1, 1)..Date.new(2026, 12, 31)).own_cost
  end

  test "ROI operating expenses include utilities net of tenant advances" do
    calc = RoiCalculator.new(@property, Date.new(2026, 12, 31))
    assert_equal 12_000, calc.ttm_operating_expenses

    other = Property.create!(name: "No utilities")
    assert_equal 0, RoiCalculator.new(other, Date.new(2026, 12, 31)).ttm_operating_expenses
  end

  test "a missing yearly bill is flagged after 13 months" do
    assert @contract.bill_missing?(Date.new(2027, 3, 1))
    assert_not @contract.bill_missing?(Date.new(2026, 12, 1))
  end
end
