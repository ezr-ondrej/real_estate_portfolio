# Sub-meter consumption of one unit for one supplier bill (allocation method "meter").
class UtilityConsumption < ApplicationRecord
  include Auditable

  ENUMS = {}.freeze

  belongs_to :utility_bill
  belongs_to :unit

  validates :quantity, numericality: { greater_than_or_equal_to: 0 }
  validates :unit_id, uniqueness: { scope: :utility_bill_id }

  def to_s = "#{utility_bill}: #{unit}"
end
