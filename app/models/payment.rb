class Payment < ApplicationRecord
  include Auditable

  ENUMS = {}.freeze

  belongs_to :invoice

  delegate :currency, to: :invoice, allow_nil: true

  validates :paid_on, presence: true
  validates :amount, numericality: { greater_than: 0 }
  validate :not_more_than_invoice

  def to_s = "#{invoice&.invoice_number} – #{paid_on}"

  private

  def not_more_than_invoice
    return unless invoice && amount

    already_paid = invoice.payments.where.not(id: id).sum(:amount)
    errors.add(:amount, :exceeds_invoice) if already_paid + amount > invoice.amount
  end
end
