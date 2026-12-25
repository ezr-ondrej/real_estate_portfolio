# The supplier's (usually yearly) bill: the real cost for a period, compared with the advances paid.
class UtilityBill < ApplicationRecord
  include Auditable
  include VatAmounts

  ENUMS = {}.freeze

  belongs_to :utility_contract
  has_many :consumptions, class_name: "UtilityConsumption", dependent: :destroy
  has_many :documents, as: :documentable, dependent: :destroy

  delegate :currency, to: :utility_contract, allow_nil: true

  # Leave advances_paid empty to have it calculated from the contract's monthly advances.
  before_validation :default_advances_paid

  validates :period_start, :period_end, presence: true
  validates :amount, :advances_paid, numericality: { greater_than_or_equal_to: 0 }
  validate :period_order
  validate :no_overlap_with_other_bills

  def days = (period_end - period_start).to_i + 1

  # Positive: you paid too much and get money back. Negative: you owe the supplier.
  def balance = advances_paid - amount
  def settled? = settled_on.present?

  def to_s = "#{utility_contract.label} #{period_start} – #{period_end}"

  private

  def default_advances_paid
    return unless advances_paid.nil? && utility_contract && period_start && period_end

    self.advances_paid = UtilityCosts.new(utility_contract).between(period_start, period_end).advances.round(2)
  end

  def period_order
    errors.add(:period_end, :before_start) if period_start && period_end && period_end < period_start
  end

  def no_overlap_with_other_bills
    return unless utility_contract && period_start && period_end && period_end >= period_start

    overlapping = utility_contract.bills.where.not(id: id)
                                  .where("period_start <= ? AND period_end >= ?", period_end, period_start)
    errors.add(:period_start, :overlaps) if overlapping.exists?
  end
end
