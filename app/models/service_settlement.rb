# The yearly utility statement for one tenancy: real cost vs advances. Prepared as a draft from the
# supplier bills, then issued to the tenant and marked settled when the difference was paid or refunded.
class ServiceSettlement < ApplicationRecord
  include Auditable

  STATUSES = %w[draft issued settled].freeze
  ENUMS = { status: STATUSES }.freeze

  belongs_to :lease
  has_many :lines, class_name: "ServiceSettlementLine", dependent: :destroy

  before_validation :snap_to_whole_months

  validates :period_start, :period_end, presence: true
  validates :status, inclusion: { in: STATUSES }
  validate :end_after_start
  validate :no_overlap

  delegate :currency, to: :lease, allow_nil: true

  scope :finalized, -> { where(status: %w[issued settled]) }

  def draft? = status == "draft"

  # Rebuilds the lines from the lease, the supplier bills and the payments (drafts only).
  def recalculate!
    return unless draft?

    result = SettlementCalculator.new(lease, period_start, period_end).call
    transaction do
      lines.destroy_all
      result.lines.each do |line|
        lines.create!(service_type: line.service_type, cost: line.cost, advances_charged: line.advances_charged,
                      advances_paid: line.advances_paid, estimated: line.estimated)
      end
      update!(details: result.details)
    end
  end

  def total_cost = lines.sum(&:cost)
  def total_charged = lines.sum(&:advances_charged)
  def total_paid = lines.sum(&:advances_paid)

  # Positive: the tenant owes this much (real cost minus what they have paid). Negative: you refund it.
  def balance = total_cost - total_paid
  # Real cost versus advances CHARGED: the correction to your own cost once the tenant settles.
  def adjustment = total_cost - total_charged
  def estimated? = lines.any?(&:estimated)

  # Months of the period the tenant actually lived there, used for suggesting new monthly advances.
  def months_covered
    from = [ period_start, lease.start_date ].max
    to = [ period_end, lease.end_date ].compact.min
    return 0 if to < from

    ((to - from).to_i + 1) / 30.4375
  end

  def issue!(on = Date.current) = update!(status: "issued", issued_on: on)
  def settle!(on = Date.current) = update!(status: "settled", settled_on: on)
  def reopen! = update!(status: "draft", issued_on: nil, settled_on: nil)

  def to_s = "#{lease}: #{period_start.year}"

  private

  def snap_to_whole_months
    self.period_start = period_start&.beginning_of_month
    self.period_end = period_end&.end_of_month
  end

  def end_after_start
    errors.add(:period_end, :before_start) if period_start && period_end && period_end < period_start
  end

  def no_overlap
    return unless lease && period_start && period_end

    clash = lease.settlements.where.not(id: id).where("period_start <= ? AND period_end >= ?", period_end, period_start)
    errors.add(:period_start, :overlaps) if clash.exists?
  end
end
