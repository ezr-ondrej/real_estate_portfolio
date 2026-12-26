require "test_helper"

class UtilityCoverageTest < ActiveSupport::TestCase
  setup do
    Ruleset.create!(country: "CZ", name: "Czechia", currency: "CZK", default_locale: "cs")
    @supplier = Party.create!(name: "Dodavatel", kind: "company", roles: [ "other" ])
    @flat = Property.create!(name: "Flat", property_type: "apartment")
    @house = Property.create!(name: "House", property_type: "house")
    @a = Unit.create!(property: @house, name: "A")
    @b = Unit.create!(property: @house, name: "B")
  end

  def contract(property, service, attrs = {})
    UtilityContract.create!({ property: property, supplier: @supplier, service_type: service,
                              start_date: Date.new(2020, 1, 1), monthly_advance: 1_000 }.merge(attrs))
  end

  def services(coverage) = coverage.missing.map(&:service).sort

  test "a flat with nothing set misses all four mandatory services but not the optional ones" do
    coverage = UtilityCoverage.new(@flat)
    assert_equal %w[electricity gas waste water_sewage], services(coverage)
    assert_equal :optional, coverage.cell("heating", coverage.units.first).status
    refute coverage.complete?
  end

  test "contracts, tenant handling and not-applicable all count as covered" do
    contract(@flat, "electricity")
    UtilityArrangement.create!(property: @flat, service_type: "gas", handled_by: "tenant")
    UtilityArrangement.create!(property: @flat, service_type: "waste", handled_by: "not_applicable")
    coverage = UtilityCoverage.new(@flat)
    assert_equal %w[water_sewage], services(coverage)
    unit = coverage.units.first
    assert_equal :contract, coverage.cell("electricity", unit).status
    assert_equal :tenant, coverage.cell("gas", unit).status
    assert_equal :not_applicable, coverage.cell("waste", unit).status
  end

  test "the single unit of a flat is filled in automatically on an arrangement" do
    arrangement = UtilityArrangement.create!(property: @flat, service_type: "gas")
    assert_equal @flat.units.first, arrangement.unit
  end

  test "an ended or not yet started contract does not cover the service" do
    contract(@flat, "electricity", end_date: Date.new(2023, 1, 1))
    contract(@flat, "gas", start_date: Date.current + 30)
    assert_includes services(UtilityCoverage.new(@flat)), "electricity"
    assert_includes services(UtilityCoverage.new(@flat)), "gas"
    assert_empty services(UtilityCoverage.new(@flat, Date.new(2022, 1, 1))) & %w[electricity]
  end

  test "a property-wide contract covers every unit, a unit contract only its own unit" do
    contract(@house, "electricity")
    contract(@house, "gas", unit: @a)
    coverage = UtilityCoverage.new(@house)
    assert_equal :contract, coverage.cell("electricity", @b).status
    assert coverage.cell("electricity", @b).inherited
    assert_equal :contract, coverage.cell("gas", @a).status
    assert_equal :missing, coverage.cell("gas", @b).status
    # electricity covered for both; gas missing in B; waste and water missing in both
    assert_equal 1 + 2 + 2, coverage.missing_count
  end

  test "tenant handling can be set for one unit or for the whole property" do
    UtilityArrangement.create!(property: @house, unit: @a, service_type: "water_sewage")
    UtilityArrangement.create!(property: @house, service_type: "waste")
    coverage = UtilityCoverage.new(@house)
    assert_equal :tenant, coverage.cell("water_sewage", @a).status
    assert_equal :missing, coverage.cell("water_sewage", @b).status
    assert_equal :tenant, coverage.cell("waste", @b).status
  end

  test "an arrangement is unique per service and unit, and the unit must belong to the property" do
    UtilityArrangement.create!(property: @house, unit: @a, service_type: "gas")
    dup = UtilityArrangement.new(property: @house, unit: @a, service_type: "gas")
    refute dup.valid?
    other = UtilityArrangement.new(property: @flat, unit: @a, service_type: "gas")
    refute other.valid?
  end

  test "all_missing lists only properties with gaps" do
    %w[electricity gas waste water_sewage].each { |s| contract(@flat, s) }
    assert_equal [ @house ], UtilityCoverage.all_missing.map(&:property)
  end

  test "contracts of other service types are listed apart from the grid" do
    internet = contract(@flat, "internet_tv")
    assert_equal [ internet ], UtilityCoverage.new(@flat).other_contracts
  end

  test "a tenant-handled service creates no settlement lines" do
    UtilityArrangement.create!(property: @flat, service_type: "electricity")
    tenant = Party.create!(name: "T", roles: [ "tenant" ])
    lease = Lease.create!(property: @flat, tenant: tenant, start_date: Date.new(2026, 1, 1), monthly_rent: 10_000, due_day: 5)
    result = SettlementCalculator.new(lease, Date.new(2026, 1, 1), Date.new(2026, 12, 31)).call
    assert_empty result.lines
  end

  test "the overview data for all properties loads without a query per contract or month" do
    c = contract(@flat, "electricity")
    UtilityAdvanceChange.create!(utility_contract: c, effective_on: Date.new(2026, 6, 1), monthly_amount: 2_000)
    contract(@house, "gas")
    range = Date.new(2026, 1, 1)..Date.new(2026, 12, 31)
    properties = UtilityCoverage.with_preloads(Property.order(:name)).to_a

    queries = []
    counter = ->(*, payload) { queries << payload[:sql] unless payload[:name] == "SCHEMA" || payload[:cached] }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") do
      properties.each { |p| UtilityCoverage.new(p).cells }
      overviews = properties.map { |p| UtilityOverview.new(p, range) }
      overviews.each { |o| o.rows.each { |r| r.contract.to_s } }
    end
    assert_empty queries.grep(/utility_advance_changes|utility_bills|utility_contracts|"units"|utility_arrangements/)
    assert_equal 1_000, properties.find { |p| p == @flat }.utility_contracts.first.advance_on(Date.new(2026, 5, 1))
    assert_equal 2_000, properties.find { |p| p == @flat }.utility_contracts.first.advance_on(Date.new(2026, 7, 1))
  end
end
