class ServiceSettlementLine < ApplicationRecord
  include Auditable

  ENUMS = { service_type: UtilityContract::SERVICE_TYPES + [ "all" ] }.freeze

  belongs_to :service_settlement

  delegate :lease, to: :service_settlement

  validates :service_type, inclusion: { in: ENUMS[:service_type] }
  validates :cost, :advances_charged, :advances_paid, numericality: { greater_than_or_equal_to: 0 }

  def currency = lease.currency
  def balance = cost - advances_paid

  def to_s = service_type
end
