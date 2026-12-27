require "test_helper"

class ApplicationHelperTest < ActionView::TestCase
  setup { Ruleset.create!(country: "CZ", name: "Czechia", currency: "CZK", default_locale: "cs") }

  test "a plain column ending in _id is shown as text" do
    party = Party.create!(name: "Novák s.r.o.", kind: "company", tax_id: "CZ12345678")
    assert_equal "CZ12345678", display_value(party, :tax_id)
  end

  test "a foreign key shows the linked record" do
    supplier = Party.create!(name: "Dodavatel", kind: "company", roles: [ "other" ])
    property = Property.create!(name: "Flat", property_type: "apartment")
    contract = UtilityContract.create!(property: property, supplier: supplier, service_type: "gas",
                                       start_date: Date.new(2026, 1, 1), monthly_advance: 100)
    assert_equal "Dodavatel", display_value(contract, :supplier_id)
    assert_equal "Flat", display_value(contract, :property_id)
  end
end
