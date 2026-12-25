# New interest rate and/or instalment from a month on (e.g. after the fixation ends).
class LoanTerm < ApplicationRecord
  include Auditable

  ENUMS = {}.freeze

  belongs_to :loan

  before_validation { self.effective_on = effective_on&.beginning_of_month }

  validates :effective_on, presence: true, uniqueness: { scope: :loan_id }
  validates :interest_rate, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 100 }
  validates :monthly_payment, numericality: { greater_than: 0 }

  def to_s = "#{loan}: #{effective_on}"
end
