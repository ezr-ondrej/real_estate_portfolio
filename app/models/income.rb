class Income < ApplicationRecord
  include Auditable
  include AssumesSingleUnit

  # Rent is NOT entered here: it is calculated from leases (see Lease / RentCharge).
  # "rent" stays valid only so older manual entries keep working.
  CATEGORIES = %w[service_charges other].freeze
  LEGACY_CATEGORIES = %w[rent].freeze
  ENUMS = { category: CATEGORIES }.freeze

  belongs_to :property
  belongs_to :unit, optional: true
  belongs_to :tenant, class_name: "Party", optional: true

  delegate :currency, to: :property, allow_nil: true

  validates :received_on, presence: true
  validates :category, inclusion: { in: CATEGORIES + LEGACY_CATEGORIES }
  validates :amount, numericality: { greater_than: 0 }
  validate :unit_belongs_to_property

  def to_s = "#{received_on} · #{I18n.t("enums.income.category.#{category}", default: category)}"

  private

  def unit_belongs_to_property
    errors.add(:unit_id, :invalid) if unit && property && unit.property_id != property_id
  end
end
