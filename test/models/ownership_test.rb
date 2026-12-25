require "test_helper"

class OwnershipTest < ActiveSupport::TestCase
  setup do
    Ruleset.create!(country: "CZ", name: "Czechia", currency: "CZK", default_locale: "cs")
    @property = Property.create!(name: "Main St 5")
    @me = Owner.create!(name: "Me", kind: "individual")
    @company = Owner.create!(name: "My Co s.r.o.", kind: "company", vat_recoverable: true)
  end

  test "property takes its currency from the country ruleset" do
    assert_equal "CZK", @property.currency
  end

  test "shares in the same period cannot exceed 100 percent" do
    Ownership.create!(owner: @me, property: @property, share_percent: 100, valid_from: Date.new(2025, 1, 1))
    second = Ownership.new(owner: @company, property: @property, share_percent: 10, valid_from: Date.new(2026, 1, 1))
    assert_not second.valid?
    assert second.errors.of_kind?(:share_percent, :exceeds_total)
  end

  test "transfer to a company is allowed once the first ownership has ended" do
    Ownership.create!(owner: @me, property: @property, share_percent: 100,
                      valid_from: Date.new(2025, 1, 1), valid_to: Date.new(2026, 6, 30))
    transfer = Ownership.new(owner: @company, property: @property, share_percent: 100, valid_from: Date.new(2026, 7, 1))
    assert transfer.valid?, transfer.errors.full_messages.to_sentence
  end

  test "end date cannot precede start date" do
    o = Ownership.new(owner: @me, property: @property, valid_from: Date.new(2026, 5, 1), valid_to: Date.new(2026, 4, 1))
    assert_not o.valid?
  end
end
