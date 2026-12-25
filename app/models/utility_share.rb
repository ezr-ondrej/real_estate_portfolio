# Fixed percentage of a contract's cost that a unit bears (allocation method "fixed_percent").
class UtilityShare < ApplicationRecord
  include Auditable

  ENUMS = {}.freeze

  belongs_to :utility_contract
  belongs_to :unit

  validates :share_percent, numericality: { greater_than: 0, less_than_or_equal_to: 100 }
  validates :unit_id, uniqueness: { scope: :utility_contract_id }
  validate :unit_in_contract_property
  validate :total_within_100

  def to_s = "#{utility_contract}: #{unit}"

  private

  def unit_in_contract_property
    errors.add(:unit_id, :invalid) if unit && utility_contract && unit.property_id != utility_contract.property_id
  end

  def total_within_100
    return unless utility_contract && share_percent

    others = utility_contract.shares.where.not(id: id).sum(:share_percent)
    errors.add(:share_percent, :exceeds_total) if others + share_percent > 100
  end
end
