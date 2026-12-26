# Which required services of a property (per unit) are covered: by an active contract in your
# name, by "the tenant handles it", or by "not applicable" - and which are still missing.
# A contract or arrangement without a unit covers every unit of the property.
class UtilityCoverage
  Cell = Struct.new(:service, :unit, :status, :record, :inherited, keyword_init: true) do
    def missing? = status == :missing
    def covered? = %i[contract tenant not_applicable].include?(status)
  end

  attr_reader :property, :date

  def initialize(property, date = Date.current)
    @property = property
    @date = date
  end

  def mandatory = UtilityContract::MANDATORY_SERVICES
  def optional = UtilityContract::OPTIONAL_SERVICES
  def services = mandatory + optional

  # Units shown as columns; a property without units is treated as a single whole-property column.
  def units = @units ||= property.units.sort_by(&:name)
  def columns = units.empty? ? [ nil ] : units
  def single_column? = columns.size == 1

  def contracts = @contracts ||= property.utility_contracts.select { |c| c.active_on?(date) }
  def arrangements = @arrangements ||= property.utility_arrangements.to_a

  def cell(service, unit)
    contract = contracts.find { |c| c.service_type == service && c.unit_id == unit&.id } ||
               contracts.find { |c| c.service_type == service && c.unit_id.nil? }
    return build(service, unit, :contract, contract) if contract

    arrangement = arrangements.find { |a| a.service_type == service && a.unit_id == unit&.id } ||
                  arrangements.find { |a| a.service_type == service && a.unit_id.nil? }
    return build(service, unit, arrangement.handled_by.to_sym, arrangement) if arrangement

    build(service, unit, mandatory.include?(service) ? :missing : :optional, nil)
  end

  def cells = columns.flat_map { |unit| services.map { |service| cell(service, unit) } }
  def missing = cells.select(&:missing?)
  def missing_count = missing.size
  def complete? = missing.empty?

  # Contracts of the property that are not part of the required/optional grid (internet, fund, ...).
  def other_contracts = property.utility_contracts.reject { |c| services.include?(c.service_type) }

  def self.all_missing(date = Date.current)
    with_preloads(Property.order(:name)).map { |p| new(p, date) }.select { |c| c.missing_count.positive? }
  end

  # Loads everything coverage needs for many properties in a handful of queries.
  def self.with_preloads(scope)
    scope.includes(:units, :utility_arrangements, utility_contracts: %i[supplier unit bills advance_changes])
  end

  private

  def build(service, unit, status, record)
    Cell.new(service: service, unit: unit, status: status, record: record,
             inherited: record.present? && record.unit_id.nil? && unit.present?)
  end
end
