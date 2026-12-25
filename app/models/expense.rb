class Expense < ApplicationRecord
  include Auditable
  include AssumesSingleUnit
  include VatAmounts

  # capital_improvement counts as investment (added to the amount invested), the rest
  # are operating expenses (deducted from income to get net operating income).
  CATEGORIES = %w[maintenance repairs insurance property_tax utilities management_fee accounting
                  loan_interest legal advertising capital_improvement other].freeze
  ENUMS = { category: CATEGORIES }.freeze

  belongs_to :property
  belongs_to :unit, optional: true
  belongs_to :payee, class_name: "Party", optional: true
  has_many :documents, as: :documentable, dependent: :destroy

  delegate :currency, to: :property, allow_nil: true

  validates :incurred_on, presence: true
  validates :category, inclusion: { in: CATEGORIES }
  validates :amount, numericality: { greater_than: 0 }
  validate :unit_belongs_to_property

  def capital? = category == "capital_improvement"

  def to_s = "#{incurred_on} · #{I18n.t("enums.expense.category.#{category}", default: category)} · #{amount}"

  private

  def unit_belongs_to_property
    errors.add(:unit_id, :invalid) if unit && property && unit.property_id != property_id
  end
end
