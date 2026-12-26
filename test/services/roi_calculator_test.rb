require "test_helper"

class RoiCalculatorTest < ActiveSupport::TestCase
  TODAY = Date.new(2026, 12, 31)

  setup do
    Ruleset.create!(country: "CZ", name: "Czechia", currency: "CZK", default_locale: "cs")
    @property = Property.create!(name: "Main St 5", purchase_price: 5_000_000)
    @me = Owner.create!(name: "Me", kind: "individual")
    Ownership.create!(owner: @me, property: @property, share_percent: 100, valid_from: Date.new(2025, 1, 1))
  end

  def calc = RoiCalculator.new(@property.reload, TODAY)

  test "invested adds purchase price, construction invoices and capital improvements" do
    project = Project.create!(property: @property, name: "Reno")
    contractor = Party.create!(name: "Builder", roles: [ "contractor" ])
    Invoice.create!(project: project, contractor: contractor, invoice_number: "1", amount: 500_000)
    Expense.create!(property: @property, category: "capital_improvement", incurred_on: TODAY, amount: 100_000)
    Expense.create!(property: @property, category: "repairs", incurred_on: TODAY, amount: 10_000)

    assert_equal 5_600_000, calc.invested
  end

  test "trailing twelve month income, operating expenses, NOI and yields" do
    12.times { |m| Income.create!(property: @property, category: "rent", received_on: Date.new(2026, m + 1, 5), amount: 20_000) }
    Income.create!(property: @property, category: "rent", received_on: Date.new(2025, 6, 5), amount: 99_999) # outside window
    Expense.create!(property: @property, category: "insurance", incurred_on: Date.new(2026, 3, 1), amount: 60_000)

    c = calc
    assert_equal 240_000, c.ttm_income
    assert_equal 60_000, c.ttm_operating_expenses
    assert_equal 180_000, c.ttm_noi
    assert_in_delta 0.048, c.gross_yield, 0.0001
    assert_in_delta 0.036, c.net_yield, 0.0001
  end

  test "projection with flat assumptions" do
    RoiAssumption.create!(property: @property, expected_monthly_rent: 20_000, expected_annual_expenses: 60_000, horizon_years: 2)

    c = calc
    assert_equal 2, c.projection.size
    assert_in_delta 180_000, c.projection.first.net, 0.01
    assert_in_delta 360_000, c.cumulative_net, 0.01
    assert_in_delta 360_000, c.total_gain, 0.01 # value stays at invested (no appreciation)
    assert_in_delta 0.072, c.total_roi, 0.0001
    assert_nil c.payback_year
  end

  test "growth, occupancy and selling costs are applied" do
    PropertyValuation.create!(property: @property, valued_on: Date.new(2026, 6, 1), value: 5_000_000, source: "own_estimate")
    RoiAssumption.create!(property: @property, expected_monthly_rent: 20_000, occupancy_pct: 50,
                          expected_annual_expenses: 0, rent_growth_pct: 10, appreciation_pct: 10,
                          selling_cost_pct: 10, horizon_years: 2)
    c = calc
    assert_in_delta 120_000, c.projection[0].income, 0.01
    assert_in_delta 132_000, c.projection[1].income, 0.01
    assert_in_delta 6_050_000, c.projection.last.value, 0.01
    assert_in_delta 5_445_000, c.exit_value, 0.01
  end

  test "VAT is excluded when the owner can reclaim it" do
    @me.update!(vat_recoverable: true)
    Expense.create!(property: @property, category: "capital_improvement", incurred_on: TODAY, amount: 121_000, vat_rate: 21)
    assert calc.net_of_vat?
    assert_equal 5_100_000, calc.invested
  end

  test "not projectable without data" do
    empty = Property.create!(name: "Empty")
    assert_not RoiCalculator.new(empty, TODAY).projectable?
  end
end
