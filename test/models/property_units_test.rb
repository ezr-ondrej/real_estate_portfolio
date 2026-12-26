require "test_helper"

class PropertyUnitsTest < ActiveSupport::TestCase
  setup do
    Ruleset.create!(country: "CZ", name: "Czechia", currency: "CZK", default_locale: "cs")
  end

  test "a flat automatically gets exactly one unit" do
    flat = Property.create!(name: "Flat 1", property_type: "apartment")
    assert_equal 1, flat.units.count
    assert_equal flat.units.first, flat.single_unit
    flat.update!(name: "Flat 1b")
    assert_equal 1, flat.units.count
  end

  test "other property types start without units" do
    house = Property.create!(name: "House", property_type: "house")
    assert_equal 0, house.units.count
    assert_nil house.single_unit
  end

  test "records for a flat pick up its unit automatically" do
    flat = Property.create!(name: "Flat 2", property_type: "apartment")
    tenant = Party.create!(name: "Jan Novák", roles: [ "tenant" ])
    lease = Lease.create!(property: flat, tenant: tenant, start_date: Date.new(2026, 1, 1), monthly_rent: 10_000)
    income = Income.create!(property: flat, category: "other", received_on: Date.new(2026, 1, 5), amount: 100)
    expense = Expense.create!(property: flat, category: "repairs", incurred_on: Date.new(2026, 1, 5), amount: 100)
    project = Project.create!(property: flat, name: "Reno")
    assert_equal [ flat.single_unit ] * 4, [ lease.unit, income.unit, expense.unit, project.unit ]
  end

  test "houses keep unit optional and an explicit unit is never overwritten" do
    house = Property.create!(name: "House 3", property_type: "house")
    a = Unit.create!(property: house, name: "A")
    tenant = Party.create!(name: "Eva", roles: [ "tenant" ])
    without_unit = Lease.create!(property: house, tenant: tenant, start_date: Date.new(2026, 1, 1), monthly_rent: 5_000)
    with_unit = Lease.create!(property: house, unit: a, tenant: tenant, start_date: Date.new(2026, 1, 1), monthly_rent: 5_000)
    assert_nil without_unit.unit
    assert_equal a, with_unit.unit
  end

  test "an unused flat can be deleted together with its automatic unit, a rented one cannot" do
    free = Property.create!(name: "Free flat", property_type: "apartment")
    assert free.destroy
    assert_equal 0, Unit.where(property_id: free.id).count

    rented = Property.create!(name: "Rented flat", property_type: "apartment")
    tenant = Party.create!(name: "Eva", roles: [ "tenant" ])
    Lease.create!(property: rented, tenant: tenant, start_date: Date.new(2026, 1, 1), monthly_rent: 5_000)
    assert_not rented.destroy
    assert_equal 1, Unit.where(property_id: rented.id).count
  end

  test "a unit of a flat is shown as the property name" do
    flat = Property.create!(name: "Flat 4", property_type: "apartment")
    assert_equal "Flat 4", flat.single_unit.to_s
    house = Property.create!(name: "House 4", property_type: "house")
    assert_equal "House 4 / A", Unit.create!(property: house, name: "A").to_s
  end
end
