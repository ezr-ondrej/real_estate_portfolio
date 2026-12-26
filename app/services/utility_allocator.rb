# Splits the cost of ONE utility contract between the tenants for a date range.
#
# Works day by day: each day costs bill amount / bill days (or, for days without a supplier bill,
# the monthly advance spread over the month as an estimate). Each day's cost is divided between
# the units by the contract's allocation method; a unit's part is charged to the lease running there
# that day, and stays with the owner when the unit is vacant.
#
#   area           floor area of each unit
#   persons        persons living in each occupied unit (vacant units bear nothing)
#   equal          the same for every unit
#   fixed_percent  the percentages entered for the units (the rest stays with the owner)
#   meter          sub-meter consumption entered per unit for the bill (equal when none is entered)
#
# A contract in the name of one unit, or a property with one unit (a flat), goes 100% to that unit.
class UtilityAllocator
  Result = Struct.new(:by_lease, :owner_cost, :total_cost, :estimated_days, :bills, keyword_init: true)

  def initialize(contract)
    @contract = contract
    @bills = contract.bills.includes(:consumptions).to_a
    @units = contract.unit ? [ contract.unit ] : contract.property.units.to_a
    @leases = contract.property.leases.to_a
    @shares = contract.shares.to_h { |share| [ share.unit_id, share.share_percent ] }
  end

  def allocate(from, to)
    by_lease = Hash.new(0)
    owner = BigDecimal(0)
    total = BigDecimal(0)
    estimated_days = 0
    used_bills = []

    (from..to).each do |day|
      next unless active?(day)

      bill = bill_on(day)
      cost = bill ? bill.amount / bill.days : estimated_day_cost(day)
      estimated_days += 1 unless bill
      used_bills << bill if bill && !used_bills.include?(bill)
      total += cost

      assigned = BigDecimal(0)
      day_shares(day, bill).each do |unit, fraction|
        lease = lease_for(unit, day)
        next unless lease # vacant: the owner keeps this part

        part = cost * fraction
        by_lease[lease] += part
        assigned += part
      end
      owner += cost - assigned
    end

    Result.new(by_lease: by_lease, owner_cost: owner, total_cost: total, estimated_days: estimated_days, bills: used_bills)
  end

  private

  def active?(day) = @contract.start_date <= day && (@contract.end_date.nil? || day <= @contract.end_date)
  def bill_on(day) = @bills.find { |bill| bill.period_start <= day && day <= bill.period_end }
  def estimated_day_cost(day) = @contract.advance_on(day) / day.end_of_month.day

  # The lease running in `unit` on `day`. A lease without a unit counts for a property with a single unit,
  # and for a property without units (then `unit` is nil).
  def lease_for(unit, day)
    @leases.find do |lease|
      next false unless lease.active?(day)

      unit.nil? || lease.unit_id == unit.id || (lease.unit_id.nil? && @units.one?)
    end
  end

  # { unit => fraction of the day's cost }. Fractions may add up to less than 1 (the rest is the owner's).
  def day_shares(day, bill)
    return { nil => BigDecimal(1) } if @units.empty? # property without units: whoever rents it
    return { @units.first => BigDecimal(1) } if @units.one?

    weights, basis =
      case @contract.allocation_method
      when "area" then weigh { |unit| (unit.area_m2 || 0).to_d }
      when "persons" then weigh { |unit| (lease_for(unit, day)&.occupants || 0).to_d }
      when "fixed_percent" then [ @units.to_h { |unit| [ unit, (@shares[unit.id] || 0).to_d ] }, BigDecimal(100) ]
      when "meter" then meter_weights(bill)
      else weigh { BigDecimal(1) }
      end

    return {} if basis.nil? || basis.zero?

    weights.transform_values { |weight| weight / basis }
  end

  def weigh
    weights = @units.to_h { |unit| [ unit, yield(unit) ] }
    [ weights, weights.values.sum ]
  end

  def meter_weights(bill)
    readings = bill ? bill.consumptions.to_h { |reading| [ reading.unit_id, reading.quantity ] } : {}
    return weigh { BigDecimal(1) } if readings.empty?

    weigh { |unit| (readings[unit.id] || 0).to_d }
  end
end
