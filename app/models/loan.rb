# A loan (normally a mortgage) taken for a property. The monthly instalments are calculated
# from the terms, not typed in; the balance is an estimate that you can correct from a bank statement.
class Loan < ApplicationRecord
  include Auditable

  KINDS = %w[mortgage other].freeze
  ENUMS = { kind: KINDS }.freeze

  belongs_to :property
  belongs_to :lender, class_name: "Party", optional: true
  has_many :terms, class_name: "LoanTerm", dependent: :destroy
  has_many :documents, as: :documentable, dependent: :destroy

  delegate :currency, to: :property, allow_nil: true

  validates :name, presence: true
  validates :kind, inclusion: { in: KINDS }
  validates :principal, numericality: { greater_than: 0 }
  validates :start_date, presence: true
  validates :interest_rate, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 100 }
  validates :monthly_payment, numericality: { greater_than: 0 }
  validates :payment_day, numericality: { only_integer: true, in: 1..28 }
  validates :balance_confirmed, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
  validate :end_after_start
  validate :confirmed_balance_needs_date

  def schedule = LoanSchedule.new(self)

  # Estimated balance after the instalments paid up to `date`.
  def balance_on(date = Date.current) = schedule.balance_on(date)
  def current_balance = balance_on(Date.current)

  # Rate and instalment in force for the month containing `date`.
  def terms_on(date)
    month = date.beginning_of_month
    term = terms.where("effective_on <= ?", month).order(:effective_on).last
    term ? { rate: term.interest_rate, payment: term.monthly_payment } : { rate: interest_rate, payment: monthly_payment }
  end

  def current_rate = terms_on(Date.current)[:rate]
  def current_payment = active?(Date.current) ? terms_on(Date.current)[:payment] : 0
  def active?(date = Date.current) = date > start_date && current_balance_positive?(date)

  def fixation_ending_soon?(today = Date.current)
    fixation_until.present? && fixation_until <= today.next_month(6)
  end

  def remaining_months(today = Date.current) = schedule.rows.count { |row| row.paid_on > today }

  def to_s = name

  private

  def current_balance_positive?(date) = balance_on(date) > 0.005

  def end_after_start
    errors.add(:end_date, :before_start) if end_date && start_date && end_date < start_date
  end

  def confirmed_balance_needs_date
    errors.add(:balance_confirmed_on, :blank) if balance_confirmed && balance_confirmed_on.nil?
    errors.add(:balance_confirmed, :blank) if balance_confirmed_on && balance_confirmed.nil?
  end
end
