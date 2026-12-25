# Inputs for the projected ROI of one property. Defaults are deliberately neutral
# (no growth) so a projection never looks better than what you typed in.
class RoiAssumption < ApplicationRecord
  include Auditable

  ENUMS = {}.freeze

  belongs_to :property

  validates :property_id, uniqueness: true
  validates :occupancy_pct, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 100 }
  validates :selling_cost_pct, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 50 }
  validates :rent_growth_pct, :expense_growth_pct, :appreciation_pct,
            numericality: { greater_than_or_equal_to: -50, less_than_or_equal_to: 100 }
  validates :horizon_years, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: 50 }
  validates :expected_monthly_rent, :expected_annual_expenses,
            numericality: { greater_than_or_equal_to: 0 }, allow_nil: true

  def expected_annual_income
    expected_monthly_rent && expected_monthly_rent * 12 * occupancy_pct / 100
  end

  def to_s = property.to_s
end
