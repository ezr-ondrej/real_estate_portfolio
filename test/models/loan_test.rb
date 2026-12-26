require "test_helper"

class LoanTest < ActiveSupport::TestCase
  setup do
    Ruleset.create!(country: "CZ", name: "Czechia", currency: "CZK", default_locale: "cs")
    @property = Property.create!(name: "Main St 5", purchase_price: 5_000_000)
    @tenant = Party.create!(name: "Jan Novák", roles: [ "tenant" ])
  end

  def loan(attrs = {})
    Loan.create!({ property: @property, name: "Mortgage", principal: 1_200_000, start_date: Date.new(2026, 1, 15),
                   interest_rate: 12, monthly_payment: 20_000, payment_day: 10 }.merge(attrs))
  end

  test "schedule: first instalment is the month after drawdown, interest on the balance" do
    row = loan.schedule.rows.first
    assert_equal Date.new(2026, 2, 1), row.month
    assert_equal Date.new(2026, 2, 10), row.paid_on
    assert_equal 12_000, row.interest # 1,200,000 x 12% / 12
    assert_equal 8_000, row.principal
    assert_equal 1_192_000, row.balance
  end

  test "a zero-rate loan is repaid in equal steps and the last instalment is smaller" do
    l = loan(principal: 100_000, interest_rate: 0, monthly_payment: 30_000)
    payments = l.schedule.rows.map(&:payment)
    assert_equal [ 30_000, 30_000, 30_000, 10_000 ], payments
    assert_equal 0, l.schedule.rows.last.balance
  end

  test "terms change the rate and payment from their month" do
    l = loan(principal: 1_200_000)
    LoanTerm.create!(loan: l, effective_on: Date.new(2026, 6, 20), interest_rate: 6, monthly_payment: 15_000)
    rows = l.schedule.rows
    assert_equal 20_000, rows.find { |r| r.month == Date.new(2026, 5, 1) }.payment
    june = rows.find { |r| r.month == Date.new(2026, 6, 1) }
    assert_equal 15_000, june.payment
    assert_equal 6, june.rate
  end

  test "a confirmed balance replaces the estimate from that month on" do
    l = loan(balance_confirmed: 1_000_000, balance_confirmed_on: Date.new(2026, 3, 31))
    rows = l.schedule.rows
    assert_equal 1_000_000, rows.find { |r| r.month == Date.new(2026, 3, 1) }.balance
    april = rows.find { |r| r.month == Date.new(2026, 4, 1) }
    assert_equal 10_000, april.interest # 1,000,000 x 1%
  end

  test "balance on a date counts only instalments already paid" do
    l = loan
    assert_equal 1_200_000, l.balance_on(Date.new(2026, 2, 9))
    assert_equal 1_192_000, l.balance_on(Date.new(2026, 2, 10))
    assert_equal 0, l.balance_on(Date.new(2025, 12, 1))
  end

  test "the loan stops at its final maturity and leaves the rest outstanding" do
    l = loan(end_date: Date.new(2026, 3, 31))
    assert_equal 2, l.schedule.rows.size
    assert l.schedule.rows.last.balance.positive?
  end

  test "fixation reminder" do
    l = loan(fixation_until: Date.current + 90)
    assert l.fixation_ending_soon?
    assert_not loan(fixation_until: Date.current + 400, name: "Other").fixation_ending_soon?
  end

  test "cashflow is net operating income minus loan payments" do
    lease = Lease.create!(property: @property, tenant: @tenant, start_date: Date.new(2026, 1, 1), monthly_rent: 30_000, due_day: 5)
    RentChargeGenerator.sync(lease, Date.new(2026, 12, 31))
    loan(start_date: Date.new(2025, 12, 15)) # instalments Jan..Dec 2026

    calc = RoiCalculator.new(@property.reload, Date.new(2026, 12, 31))
    assert calc.levered?
    assert_equal 360_000, calc.ttm_noi
    assert_equal 240_000, calc.ttm_debt_service # 12 x 20,000
    assert_equal 120_000, calc.ttm_cashflow
    assert_equal 10_000, calc.monthly_cashflow
    assert_in_delta 1.5, calc.dscr, 0.0001
    assert_equal 1_200_000, calc.loans_principal
    assert_equal 3_800_000, calc.equity_invested
    assert_in_delta 120_000.0 / 3_800_000, calc.cash_on_cash, 0.0001
    assert_equal calc.ttm_interest + calc.ttm_principal_repaid, calc.ttm_debt_service
  end

  test "without loans cashflow equals net operating income" do
    calc = RoiCalculator.new(@property, Date.new(2026, 12, 31))
    assert_not calc.levered?
    assert_equal calc.ttm_noi, calc.ttm_cashflow
    assert_nil calc.dscr
  end

  test "levered projection subtracts payments and the remaining loan" do
    RoiAssumption.create!(property: @property, expected_monthly_rent: 30_000, expected_annual_expenses: 0, horizon_years: 2)
    loan(start_date: Date.new(2026, 12, 15), interest_rate: 0, principal: 480_000, monthly_payment: 20_000)

    calc = RoiCalculator.new(@property.reload, Date.new(2026, 12, 31)) # year 1 = Jan..Dec 2027
    year1, year2 = calc.projection
    assert_in_delta 240_000, year1.debt_service, 0.01
    assert_in_delta 120_000, year1.cashflow, 0.01 # 360,000 rent - 240,000 payments
    assert_in_delta 240_000, year1.loan_balance, 0.01
    assert_in_delta 0, year2.loan_balance, 0.01
    assert_in_delta 240_000, year2.cumulative_cashflow, 0.01
    # equity = 5,000,000 - 480,000; value unchanged, no loan left at the end
    assert_in_delta((240_000 + 5_000_000 - 0 - 4_520_000) / 4_520_000.0, calc.levered_roi, 0.0001)
  end

  test "portfolio totals add up per currency" do
    other = Property.create!(name: "Second", purchase_price: 1_000_000)
    loan(start_date: Date.new(2025, 12, 15))
    Loan.create!(property: other, name: "M2", principal: 500_000, start_date: Date.new(2025, 12, 15),
                 interest_rate: 0, monthly_payment: 10_000)
    calcs = [ @property, other ].map { |p| RoiCalculator.new(p.reload, Date.new(2026, 12, 31)) }
    totals = PortfolioFinance.new(calcs).totals
    assert_equal 1, totals.size
    assert_equal "CZK", totals.first.currency
    assert_equal 360_000, totals.first.ttm_debt_service # 12 x (20,000 + 10,000)
    assert_equal(-30_000, totals.first.monthly_cashflow)
  end
end
