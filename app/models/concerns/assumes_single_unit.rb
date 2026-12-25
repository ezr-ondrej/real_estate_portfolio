# For records that can point at a unit (lease, income, expense, ...): when the property is a
# flat with exactly one unit, that unit is filled in automatically.
module AssumesSingleUnit
  extend ActiveSupport::Concern

  included do
    before_validation :assume_single_unit
  end

  private

  def assume_single_unit
    self.unit ||= property.single_unit if property
  end
end
