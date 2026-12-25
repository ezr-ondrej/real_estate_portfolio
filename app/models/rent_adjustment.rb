# A change of the monthly rent from a given month on (indexation or agreement).
class RentAdjustment < ApplicationRecord
  include Auditable

  REASONS = %w[indexation_fixed indexation_cpi agreement].freeze
  ENUMS = { reason: REASONS }.freeze

  belongs_to :lease

  attr_accessor :skip_sync

  before_validation { self.effective_on = effective_on&.beginning_of_month }

  validates :effective_on, presence: true, uniqueness: { scope: :lease_id }
  validates :monthly_rent, numericality: { greater_than: 0 }
  validates :reason, inclusion: { in: REASONS }

  after_save { RentChargeGenerator.sync(lease) unless skip_sync }
  after_destroy { RentChargeGenerator.sync(lease) }

  def to_s = "#{lease}: #{effective_on}"
end
