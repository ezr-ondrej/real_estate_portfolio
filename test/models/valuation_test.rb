require "test_helper"

class ValuationTest < ActiveSupport::TestCase
  TODAY = Date.new(2026, 12, 31)

  setup do
    Ruleset.create!(country: "CZ", name: "Czechia", currency: "CZK", default_locale: "cs")
    @property = Property.create!(name: "Main St 5", purchase_price: 5_000_000, purchase_date: Date.new(2024, 6, 1))
    tenant = Party.create!(name: "Jan Novák", roles: [ "tenant" ])
    lease = Lease.create!(property: @property, tenant: tenant, start_date: Date.new(2026, 1, 1), monthly_rent: 30_000, due_day: 5)
    RentChargeGenerator.sync(lease, TODAY)
  end

  def value(on, amount, attrs = {})
    PropertyValuation.create!({ property: @property, valued_on: on, value: amount, source: "own_estimate" }.merge(attrs))
  end

  def calc = RoiCalculator.new(@property.reload, TODAY)

  test "the latest valuation up to today is the current value; future ones are ignored" do
    value(Date.new(2025, 1, 1), 5_100_000)
    value(Date.new(2026, 6, 1), 5_500_000)
    value(Date.new(2027, 3, 1), 9_000_000)
    assert_equal 5_500_000, calc.current_value
    assert_equal Date.new(2026, 6, 1), calc.value_as_of
  end

  test "without a valuation nothing about value or return to date is shown" do
    c = calc
    assert_nil c.current_value
    assert_nil c.appreciation
    assert_nil c.roi_to_date
    assert c.value_stale?
    assert_equal c.invested, c.start_value # projection falls back to the invested amount
  end

  test "appreciation, return to date and stale check" do
    value(Date.new(2026, 6, 1), 5_500_000)
    c = calc
    assert_equal 500_000, c.appreciation
    assert_in_delta 0.1, c.appreciation_pct, 0.0001
    assert_in_delta 0.0489, c.annualized_appreciation, 0.0005 # 10% over ~2 years
    assert_equal 500_000, c.unrealized_gain
    assert_equal 360_000, c.cumulative_noi
    assert_equal 860_000, c.total_return_to_date
    assert_in_delta 0.172, c.roi_to_date, 0.0001
    assert_not c.value_stale?

    PropertyValuation.delete_all
    value(Date.new(2025, 6, 1), 5_200_000)
    assert calc.value_stale?
  end

  test "the projection starts from the current value" do
    value(Date.new(2026, 6, 1), 5_500_000)
    RoiAssumption.create!(property: @property, expected_monthly_rent: 30_000, expected_annual_expenses: 0,
                          appreciation_pct: 10, horizon_years: 2)
    assert_in_delta 6_050_000, calc.projection.first.value, 0.01 # 5.5M x 1.10
  end

  test "return on own money to date and sale proceeds when there is a loan" do
    value(Date.new(2026, 6, 1), 5_500_000)
    RoiAssumption.create!(property: @property, selling_cost_pct: 10, horizon_years: 5)
    Loan.create!(property: @property, name: "Mortgage", principal: 1_200_000, start_date: Date.new(2025, 12, 15),
                 interest_rate: 0, monthly_payment: 20_000)
    c = calc
    assert_equal 240_000, c.total_debt_service
    assert_equal 960_000, c.loan_balance
    assert_equal 4_540_000, c.equity_now
    assert_equal 860_000, c.levered_gain_to_date # 360,000 NOI - 240,000 payments + 4.54M equity - 3.8M invested
    assert_in_delta 860_000.0 / 3_800_000, c.levered_roi_to_date, 0.0001
    assert_equal 3_990_000, c.net_sale_proceeds # 5.5M x 0.9 - 960,000
  end

  test "portfolio totals sum only valued properties" do
    other = Property.create!(name: "Second", purchase_price: 1_000_000)
    value(Date.new(2026, 6, 1), 5_500_000)
    totals = PortfolioFinance.new([ @property.reload, other ].map { |p| RoiCalculator.new(p, TODAY) }).totals.first
    assert_equal 5_500_000, totals.value
    assert_equal 1, totals.valued_count
    assert_equal 2, totals.property_count
    assert_equal 5_500_000, totals.equity_value
  end

  test "valuation validations" do
    assert_not PropertyValuation.new(property: @property, valued_on: TODAY, value: 0, source: "own_estimate").valid?
    assert_not PropertyValuation.new(property: @property, valued_on: TODAY, value: 1, source: "gossip").valid?
  end
end
