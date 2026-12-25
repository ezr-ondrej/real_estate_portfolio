# One service-charge advance a tenant pays each month (e.g. heating 1,500), valid from a month on.
class LeaseAdvance < ApplicationRecord
  include Auditable

  ENUMS = { service_type: UtilityContract::SERVICE_TYPES }.freeze

  belongs_to :lease

  before_validation { self.effective_on = effective_on&.beginning_of_month }

  validates :service_type, inclusion: { in: UtilityContract::SERVICE_TYPES }
  validates :effective_on, presence: true, uniqueness: { scope: %i[lease_id service_type] }
  validates :monthly_amount, numericality: { greater_than_or_equal_to: 0 }

  after_save { RentChargeGenerator.sync(lease) }
  after_destroy { RentChargeGenerator.sync(lease) }

  def to_s = "#{lease}: #{service_type} #{effective_on}"
end
