class Invoice < ApplicationRecord
  include Auditable
  include VatAmounts

  PAYMENT_STATUSES = %w[unpaid partial overdue retention_held paid].freeze
  ENUMS = { payment_status: PAYMENT_STATUSES }.freeze

  belongs_to :project
  belongs_to :budget_line, optional: true
  belongs_to :contractor, class_name: "Party"
  has_many :payments, dependent: :destroy
  has_many :documents, as: :documentable, dependent: :destroy

  delegate :currency, to: :project, allow_nil: true

  validates :invoice_number, presence: true, uniqueness: { scope: :contractor_id }
  validates :amount, numericality: { greater_than: 0 }
  validates :retention_amount, numericality: { greater_than_or_equal_to: 0 }
  validate :retention_within_amount
  validate :budget_line_in_same_project

  def paid_total = payments.sum(&:amount)
  def outstanding = amount - paid_total
  # What can be paid now: everything except the retention (holdback).
  def payable_now = [ amount - retention_amount - paid_total, 0 ].max

  def payment_status(today = Date.current)
    paid = paid_total
    return "paid" if paid >= amount
    return "retention_held" if retention_amount.positive? && paid >= amount - retention_amount
    return "overdue" if due_date && due_date < today
    return "partial" if paid.positive?

    "unpaid"
  end

  def to_s = "#{invoice_number} (#{contractor})"

  private

  def retention_within_amount
    errors.add(:retention_amount, :less_than_or_equal_to, count: amount) if amount && retention_amount && retention_amount > amount
  end

  def budget_line_in_same_project
    errors.add(:budget_line_id, :invalid) if budget_line && budget_line.project_id != project_id
  end
end
