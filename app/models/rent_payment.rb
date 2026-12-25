# Money applied to a rent charge, either matched from a bank transaction or recorded by hand.
class RentPayment < ApplicationRecord
  include Auditable

  SOURCES = %w[manual bank].freeze
  ENUMS = { source: SOURCES }.freeze

  belongs_to :rent_charge
  belongs_to :bank_transaction, optional: true

  delegate :currency, to: :rent_charge, allow_nil: true

  after_destroy { bank_transaction&.update_columns(manual_pairing: true) unless destroyed_by_association }

  validates :paid_on, presence: true
  validates :amount, numericality: { greater_than: 0 }
  validates :source, inclusion: { in: SOURCES }
  validate :not_more_than_charge

  def to_s = "#{rent_charge} – #{paid_on}"

  private

  def not_more_than_charge
    return unless rent_charge && amount

    already_paid = rent_charge.rent_payments.where.not(id: id).sum(:amount)
    errors.add(:amount, :exceeds_invoice) if already_paid + amount > rent_charge.total
  end
end
