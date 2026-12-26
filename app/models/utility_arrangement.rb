# Marks a service as not needing a contract in your name: the tenant arranges (and pays) it
# directly, so there are no advances or settlements for it, or it simply does not exist here.
class UtilityArrangement < ApplicationRecord
  include Auditable
  include AssumesSingleUnit

  HANDLED_BY = %w[tenant not_applicable].freeze
  ENUMS = { service_type: UtilityContract::SERVICE_TYPES, handled_by: HANDLED_BY }.freeze

  belongs_to :property
  belongs_to :unit, optional: true

  validates :service_type, inclusion: { in: UtilityContract::SERVICE_TYPES }
  validates :handled_by, inclusion: { in: HANDLED_BY }
  validates :service_type, uniqueness: { scope: %i[property_id unit_id] }
  validate :unit_belongs_to_property

  def label = I18n.t("enums.utility_contract.service_type.#{service_type}", default: service_type.to_s.humanize)
  def to_s = [ label, I18n.t("enums.utility_arrangement.handled_by.#{handled_by}"), unit&.name ].compact.join(" – ")

  private

  def unit_belongs_to_property
    errors.add(:unit_id, :invalid) if unit && property && unit.property_id != property_id
  end
end
