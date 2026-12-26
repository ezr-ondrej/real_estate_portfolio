# The yearly utility settlement for one tenant: the tenant's share of the real cost of every
# rechargeable utility contract, compared with the advances they were charged and have paid.
#
# Lines are per service type when the lease has itemised advances, otherwise one line for everything.
# Payments are applied to rent first, so what is left of a monthly payment counts as service advance paid.
class SettlementCalculator
  Line = Struct.new(:service_type, :cost, :advances_charged, :advances_paid, :estimated, keyword_init: true)
  Result = Struct.new(:lines, :details, keyword_init: true)

  def initialize(lease, from, to)
    @lease = lease
    @from = from
    @to = to
  end

  def call
    lines = Hash.new { |hash, key| hash[key] = Line.new(service_type: key, cost: BigDecimal(0), advances_charged: BigDecimal(0), advances_paid: BigDecimal(0), estimated: false) }
    details = add_costs(lines)
    add_advances(lines)

    lines.each_value do |line|
      line.cost = line.cost.round(2)
      line.advances_charged = line.advances_charged.round(2)
      line.advances_paid = line.advances_paid.round(2)
    end
    Result.new(lines: lines.values.sort_by(&:service_type), details: details)
  end

  private

  def itemised? = @itemised ||= @lease.itemised_advances?

  def key_for(service_type) = itemised? ? service_type : "all"

  def contracts
    @lease.property.utility_contracts.where(rechargeable: true)
          .where("start_date <= ? AND (end_date IS NULL OR end_date >= ?)", @to, @from)
          .includes(:supplier, :unit, :bills, :shares)
  end

  def add_costs(lines)
    contracts.map do |contract|
      allocation = UtilityAllocator.new(contract).allocate(@from, @to)
      tenant_cost = allocation.by_lease[@lease]
      line = lines[key_for(contract.service_type)]
      line.cost += tenant_cost
      line.estimated ||= tenant_cost.positive? && allocation.estimated_days.positive?

      {
        "contract" => contract.to_s, "service_type" => contract.service_type, "method" => contract.allocation_method,
        "total_cost" => allocation.total_cost.round(2).to_f, "tenant_cost" => tenant_cost.round(2).to_f,
        "estimated_days" => allocation.estimated_days,
        "bills" => allocation.bills.map { |bill| { "from" => bill.period_start.to_s, "to" => bill.period_end.to_s, "amount" => bill.amount.to_f } }
      }
    end
  end

  def add_advances(lines)
    @lease.rent_charges.includes(:rent_payments).where(period_on: @from.beginning_of_month..@to).each do |charge|
      advance_lines = @lease.advance_lines_on(charge.period_on)
      total = advance_lines.values.sum
      next if total.zero? || charge.service_amount.zero?

      paid_for_services = [ [ charge.paid_total - charge.rent_amount, 0 ].max, charge.service_amount ].min
      advance_lines.each do |service_type, amount|
        fraction = amount / total
        line = lines[key_for(service_type)]
        line.advances_charged += charge.service_amount * fraction
        line.advances_paid += paid_for_services * fraction
      end
    end
  end
end
