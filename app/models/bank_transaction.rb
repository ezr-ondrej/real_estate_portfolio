# One incoming/outgoing movement on the rent account. Filled by a bank import or connector.
class BankTransaction < ApplicationRecord
  include Auditable

  STATUSES = %w[unmatched matched ignored].freeze
  ENUMS = { status: STATUSES }.freeze

  belongs_to :matched_lease, class_name: "Lease", optional: true
  has_many :rent_payments, dependent: :destroy

  before_validation { self.variable_symbol = variable_symbol.to_s.strip.presence }

  validates :external_id, :booked_on, presence: true
  validates :amount, numericality: true
  validates :status, inclusion: { in: STATUSES }

  def credit? = amount.positive?
  def allocated_total = rent_payments.sum(&:amount)
  def unallocated = amount - allocated_total
  # Oldest-first split of the unallocated money over the lease's open charges.
  def suggested_allocations(lease)
    remaining = unallocated
    lease.rent_charges.includes(:rent_payments).order(:period_on).each_with_object({}) do |charge, result|
      due = charge.outstanding
      next unless due.positive? && remaining.positive?

      take = [ due, remaining ].min
      result[charge] = take
      remaining -= take
    end
  end

  def to_s = "#{booked_on} · #{amount} #{currency}"
end
