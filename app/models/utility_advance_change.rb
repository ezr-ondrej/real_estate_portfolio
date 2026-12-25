class UtilityAdvanceChange < ApplicationRecord
  include Auditable

  ENUMS = {}.freeze

  belongs_to :utility_contract

  before_validation { self.effective_on = effective_on&.beginning_of_month }

  validates :effective_on, presence: true, uniqueness: { scope: :utility_contract_id }
  validates :monthly_amount, numericality: { greater_than_or_equal_to: 0 }

  def to_s = "#{utility_contract}: #{effective_on}"
end
