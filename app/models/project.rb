class Project < ApplicationRecord
  include Auditable
  include AssumesSingleUnit

  STATUSES = %w[planned in_progress on_hold completed cancelled].freeze
  ENUMS = { status: STATUSES }.freeze

  # One row of the budget-vs-actual table. All amounts are gross (incl. VAT).
  BudgetRow = Struct.new(:id, :label, :planned, :quoted, :invoiced, :paid, keyword_init: true)

  belongs_to :property
  belongs_to :unit, optional: true
  has_many :budget_lines, dependent: :destroy
  has_many :quotes, dependent: :destroy
  has_many :milestones, dependent: :destroy
  has_many :invoices, dependent: :restrict_with_error
  has_many :warranties, dependent: :destroy
  has_many :documents, as: :documentable, dependent: :destroy

  validates :name, presence: true
  validates :status, inclusion: { in: STATUSES }
  validate :unit_belongs_to_property
  validate :end_not_before_start

  def currency = property&.currency || "CZK"

  # Standard VAT rate of the property's country, from its ruleset (nil if unknown).
  def default_vat_rate = Ruleset.for(property&.country)&.data&.dig("vat_rates", "standard")

  def planned_total = budget_lines.sum(:planned_amount)
  def invoiced_total = invoices.sum(:amount)
  def paid_total = Payment.where(invoice_id: invoices.select(:id)).sum(:amount)
  def remaining_budget = planned_total - invoiced_total
  def over_budget? = planned_total.positive? && invoiced_total > planned_total

  def budget_rows
    rows = budget_lines.includes(:quotes, invoices: :payments).order(:category, :id).map do |line|
      BudgetRow.new(id: line.id, label: line.label, planned: line.planned_amount, quoted: line.accepted_quotes_total,
                    invoiced: line.invoiced_total, paid: line.paid_total)
    end
    loose = invoices.where(budget_line_id: nil).includes(:payments).to_a
    if loose.any?
      rows << BudgetRow.new(id: nil, label: nil, planned: 0, quoted: 0,
                            invoiced: loose.sum(&:amount), paid: loose.sum(&:paid_total))
    end
    rows
  end

  def to_s = name

  private

  def unit_belongs_to_property
    errors.add(:unit_id, :invalid) if unit && property && unit.property_id != property_id
  end

  def end_not_before_start
    errors.add(:target_end_date, :before_start) if start_date && target_end_date && target_end_date < start_date
  end
end
