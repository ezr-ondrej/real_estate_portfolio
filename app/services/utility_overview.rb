# What a property's utilities cost you in a period, and how much of it tenants paid back
# through their service-charge advances. Used by the utilities page and the ROI figures.
class UtilityOverview
  Row = Struct.new(:contract, :result, keyword_init: true)

  attr_reader :property, :range

  def initialize(property, range)
    @property = property
    @range = range
  end

  def any? = contracts.any?

  # Uses the property's preloaded contracts when the caller loaded them (see UtilityCoverage.with_preloads).
  def contracts
    @contracts ||= begin
      list = property.utility_contracts
      list = list.includes(:supplier, :unit, :bills, :advance_changes) unless list.loaded?
      list.sort_by(&:service_type)
    end
  end

  def rows
    @rows ||= contracts.map { |contract| Row.new(contract: contract, result: UtilityCosts.new(contract).between(range.begin, range.end)) }
  end

  def total_advances = rows.sum { |r| r.result.advances }
  def total_cost = rows.sum { |r| r.result.cost }
  def rechargeable_cost = rows.select { |r| r.contract.rechargeable }.sum { |r| r.result.cost }
  def own_cost = total_cost - rechargeable_cost
  def estimated? = rows.any? { |r| r.result.estimated? }

  # Service-charge advances the tenants were charged in the period (money coming back to you).
  def tenant_advances
    RentCharge.joins(:lease).where(leases: { property_id: property.id }).where(due_on: range).sum(:service_amount)
  end

  # What the utilities really cost you after tenants' advances and issued settlements: negative
  # means tenants paid more than the cost (settle it in the yearly statement).
  # Corrections from issued tenant settlements in the period (tenant's real cost share minus the
  # advances charged): extra money you are owed, or refunds you owe.
  def settlement_adjustments
    ServiceSettlementLine.joins(service_settlement: :lease)
                         .where(leases: { property_id: property.id }, service_settlements: { status: %w[issued settled], period_end: range })
                         .sum(Arel.sql("service_settlement_lines.cost - service_settlement_lines.advances_charged"))
  end

  def net_owner_cost = total_cost - tenant_advances - settlement_adjustments
end
