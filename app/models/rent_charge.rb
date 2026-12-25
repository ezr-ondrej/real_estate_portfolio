# What a tenant owes for one month, calculated from the lease. Never typed in.
class RentCharge < ApplicationRecord
  STATUSES = %w[unpaid partial overdue paid].freeze
  ENUMS = { status: STATUSES }.freeze

  belongs_to :lease
  has_many :rent_payments, dependent: :destroy

  delegate :currency, to: :lease, allow_nil: true

  def total = rent_amount + service_amount
  def paid_total = rent_payments.sum(&:amount)
  def outstanding = total - paid_total

  def status(today = Date.current)
    return "paid" if paid_total >= total
    return "overdue" if due_on < today
    return "partial" if paid_total.positive?

    "unpaid"
  end

  # Splits bank payments into the groups shown when pairing, most likely first:
  # 1. booked in the month before the due month or in the due month, 2. the following month, 3. everything else.
  def group_candidates(transactions)
    near = due_on.prev_month.beginning_of_month..due_on.end_of_month
    following = due_on.next_month.beginning_of_month..due_on.next_month.end_of_month
    groups = { near: [], following: [], rest: [] }
    transactions.each do |transaction|
      key = near.cover?(transaction.booked_on) ? :near : (following.cover?(transaction.booked_on) ? :following : :rest)
      groups[key] << transaction
    end
    groups[:near].sort_by!(&:booked_on)
    groups[:following].sort_by!(&:booked_on)
    groups[:rest].sort_by! { |transaction| -transaction.booked_on.jd } # newest first
    groups.reject { |_, list| list.empty? }
  end

  def to_s = "#{lease.tenant} · #{period_on.strftime('%m/%Y')}"
end
