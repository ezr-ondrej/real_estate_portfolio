require "test_helper"

class SettlementTest < ActiveSupport::TestCase
  YEAR = Date.new(2026, 1, 1)..Date.new(2026, 12, 31)

  setup do
    Ruleset.create!(country: "CZ", name: "Czechia", currency: "CZK", default_locale: "cs")
    @supplier = Party.create!(name: "Dodavatel", kind: "company", roles: [ "other" ])
    @house = Property.create!(name: "House", property_type: "house")
    @unit_a = Unit.create!(property: @house, name: "A", area_m2: 60)
    @unit_b = Unit.create!(property: @house, name: "B", area_m2: 40)
    @lease_a = lease(@unit_a, "Tenant A", occupants: 2)
    @lease_b = lease(@unit_b, "Tenant B", occupants: 1)
  end

  def lease(unit, name, attrs = {})
    tenant = Party.create!(name: name, roles: [ "tenant" ])
    Lease.create!({ property: unit.property, unit: unit, tenant: tenant, start_date: Date.new(2026, 1, 1),
                    monthly_rent: 20_000, due_day: 5 }.merge(attrs))
  end

  def contract(attrs = {})
    UtilityContract.create!({ property: @house, supplier: @supplier, service_type: "electricity",
                              start_date: Date.new(2026, 1, 1), monthly_advance: 3_000, allocation_method: "area" }.merge(attrs))
  end

  # 365 days, so every day costs exactly amount / 365
  def year_bill(contract, amount = 36_500)
    UtilityBill.create!(utility_contract: contract, period_start: YEAR.begin, period_end: YEAR.end, amount: amount)
  end

  def allocate(contract) = UtilityAllocator.new(contract.reload).allocate(YEAR.begin, YEAR.end)

  test "area: shared by floor area" do
    c = contract
    year_bill(c)
    result = allocate(c)
    assert_in_delta 21_900, result.by_lease[@lease_a], 0.01
    assert_in_delta 14_600, result.by_lease[@lease_b], 0.01
    assert_in_delta 0, result.owner_cost, 0.01
    assert_equal 0, result.estimated_days
  end

  test "a vacant unit's share stays with the owner" do
    @lease_b.update!(start_date: Date.new(2026, 7, 1))
    c = contract
    year_bill(c)
    result = allocate(c)
    assert_in_delta 21_900, result.by_lease[@lease_a], 0.01
    assert_in_delta 7_360, result.by_lease[@lease_b], 0.01 # 40 per day x 184 days
    assert_in_delta 7_240, result.owner_cost, 0.01 # 40 per day x 181 vacant days
  end

  test "persons: by number of occupants" do
    c = contract(allocation_method: "persons")
    year_bill(c)
    result = allocate(c)
    assert_in_delta 24_333.33, result.by_lease[@lease_a], 0.01
    assert_in_delta 12_166.67, result.by_lease[@lease_b], 0.01
  end

  test "equal: same amount per unit" do
    c = contract(allocation_method: "equal")
    year_bill(c)
    result = allocate(c)
    assert_in_delta 18_250, result.by_lease[@lease_a], 0.01
    assert_in_delta 18_250, result.by_lease[@lease_b], 0.01
  end

  test "fixed percentages; the rest stays with the owner" do
    c = contract(allocation_method: "fixed_percent")
    UtilityShare.create!(utility_contract: c, unit: @unit_a, share_percent: 50)
    UtilityShare.create!(utility_contract: c, unit: @unit_b, share_percent: 30)
    year_bill(c)
    result = allocate(c)
    assert_in_delta 18_250, result.by_lease[@lease_a], 0.01
    assert_in_delta 10_950, result.by_lease[@lease_b], 0.01
    assert_in_delta 7_300, result.owner_cost, 0.01
    assert_not UtilityShare.new(utility_contract: c, unit: Unit.create!(property: @house, name: "C"), share_percent: 30).valid?
  end

  test "meter: by sub-meter consumption on the bill" do
    c = contract(allocation_method: "meter")
    bill = year_bill(c)
    UtilityConsumption.create!(utility_bill: bill, unit: @unit_a, quantity: 300)
    UtilityConsumption.create!(utility_bill: bill, unit: @unit_b, quantity: 100)
    result = allocate(c)
    assert_in_delta 27_375, result.by_lease[@lease_a], 0.01
    assert_in_delta 9_125, result.by_lease[@lease_b], 0.01
  end

  test "a contract in the name of one unit is charged fully to that unit" do
    c = contract(unit: @unit_b)
    year_bill(c, 3_650)
    result = allocate(c)
    assert_in_delta 3_650, result.by_lease[@lease_b], 0.01
    assert_equal 0, result.by_lease[@lease_a]
  end

  test "months without a bill are estimated from the advance and flagged" do
    c = contract(monthly_advance: 1_000)
    result = allocate(c)
    assert_equal 365, result.estimated_days
    assert_in_delta 7_200, result.by_lease[@lease_a], 0.5 # 60% of 12,000
  end

  test "itemised advances: the settlement compares real cost with advances charged and paid" do
    LeaseAdvance.create!(lease: @lease_a, service_type: "electricity", effective_on: Date.new(2026, 1, 15), monthly_amount: 1_000)
    RentChargeGenerator.sync(@lease_a, YEAR.end)
    @lease_a.rent_charges.each { |charge| RentPayment.create!(rent_charge: charge, paid_on: charge.due_on, amount: charge.total) }
    c = contract
    year_bill(c)

    settlement = ServiceSettlement.create!(lease: @lease_a, period_start: YEAR.begin, period_end: YEAR.end)
    settlement.recalculate!
    line = settlement.lines.sole
    assert_equal "electricity", line.service_type
    assert_equal 21_900, line.cost
    assert_equal 12_000, line.advances_charged
    assert_equal 12_000, line.advances_paid
    assert_equal 9_900, settlement.balance # tenant owes
    assert_equal 9_900, settlement.adjustment
    assert_equal "Dodavatel", settlement.details.first["contract"].split(" – ")[1]
    assert_in_delta 11.99, settlement.months_covered, 0.01
  end

  test "payments count towards rent first; only the remainder is advance paid" do
    LeaseAdvance.create!(lease: @lease_a, service_type: "electricity", effective_on: YEAR.begin, monthly_amount: 1_000)
    RentChargeGenerator.sync(@lease_a, YEAR.end)
    @lease_a.rent_charges.order(:period_on).each_with_index do |charge, index|
      RentPayment.create!(rent_charge: charge, paid_on: charge.due_on, amount: index.zero? ? 20_500 : charge.total)
    end
    year_bill(contract)
    settlement = ServiceSettlement.create!(lease: @lease_a, period_start: YEAR.begin, period_end: YEAR.end)
    settlement.recalculate!
    assert_equal 12_000, settlement.total_charged
    assert_equal 11_500, settlement.total_paid # January: 20,500 paid, rent 20,000, so 500 of the 1,000 advance
  end

  test "a lump-sum lease gets one line for all services" do
    @lease_a.update!(service_charges: 1_500)
    RentChargeGenerator.sync(@lease_a, YEAR.end)
    year_bill(contract)
    year_bill(contract(service_type: "heating"), 12_000)

    settlement = ServiceSettlement.create!(lease: @lease_a, period_start: YEAR.begin, period_end: YEAR.end)
    settlement.recalculate!
    line = settlement.lines.sole
    assert_equal "all", line.service_type
    assert_equal 29_100, line.cost # 21,900 electricity + 7,200 heating
    assert_equal 18_000, line.advances_charged
    assert_equal 0, line.advances_paid
  end

  test "a contract that is not passed on is ignored" do
    year_bill(contract(rechargeable: false))
    settlement = ServiceSettlement.create!(lease: @lease_a, period_start: YEAR.begin, period_end: YEAR.end)
    settlement.recalculate!
    assert_equal 0, settlement.total_cost
  end

  test "settlement lifecycle, overlap check and effect on your utility cost" do
    flat = Property.create!(name: "Flat", property_type: "apartment")
    tenant = Party.create!(name: "Eva", roles: [ "tenant" ])
    flat_lease = Lease.create!(property: flat, tenant: tenant, start_date: YEAR.begin, monthly_rent: 10_000,
                               service_charges: 800, due_day: 5)
    flat_contract = UtilityContract.create!(property: flat, supplier: @supplier, service_type: "electricity",
                                            start_date: YEAR.begin, monthly_advance: 800)
    UtilityBill.create!(utility_contract: flat_contract, period_start: YEAR.begin, period_end: YEAR.end, amount: 12_000)
    RentChargeGenerator.sync(flat_lease, YEAR.end)

    settlement = ServiceSettlement.create!(lease: flat_lease, period_start: Date.new(2026, 1, 20), period_end: Date.new(2026, 12, 5))
    assert_equal YEAR.begin, settlement.period_start # snapped to whole months
    assert_equal YEAR.end, settlement.period_end
    assert_not ServiceSettlement.new(lease: flat_lease, period_start: YEAR.begin, period_end: YEAR.end).valid?

    settlement.recalculate!
    assert_equal 12_000, settlement.total_cost # flat: whole cost to its one tenant
    assert_equal 9_600, settlement.total_charged

    overview = -> { UtilityOverview.new(flat, YEAR) }
    assert_in_delta 2_400, overview.call.net_owner_cost, 0.01 # draft: not counted yet

    settlement.issue!
    assert_equal "issued", settlement.status
    assert_in_delta 0, overview.call.net_owner_cost, 0.01 # tenant will pay the 2,400 difference

    settlement.recalculate! # no effect once issued
    assert_equal "issued", settlement.reload.status

    settlement.settle!(Date.new(2027, 2, 1))
    assert_equal "settled", settlement.status
    settlement.reopen!
    assert settlement.draft?
    assert_nil settlement.issued_on
  end

  test "advance changes apply from their month" do
    LeaseAdvance.create!(lease: @lease_a, service_type: "heating", effective_on: YEAR.begin, monthly_amount: 1_000)
    LeaseAdvance.create!(lease: @lease_a, service_type: "heating", effective_on: Date.new(2026, 7, 10), monthly_amount: 1_400)
    assert_equal({ "heating" => 1_000 }, @lease_a.advance_lines_on(Date.new(2026, 6, 30)))
    assert_equal({ "heating" => 1_400 }, @lease_a.advance_lines_on(Date.new(2026, 7, 1)))
    assert_equal 1_400, @lease_a.service_amount_on(Date.new(2026, 12, 1))
  end
end
