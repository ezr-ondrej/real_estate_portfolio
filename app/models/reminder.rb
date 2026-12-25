# A to-do with an optional due date: created by you or by an AI agent ("renew the energy contract",
# "fixation ends - compare mortgage offers"). Open reminders that are due show on the dashboard.
class Reminder < ApplicationRecord
  include Auditable

  STATUSES = %w[open done].freeze
  SOURCES = %w[user agent].freeze
  SUBJECT_TYPES = %w[Property Lease Project UtilityContract Loan Warranty ServiceSettlement Invoice].freeze
  ENUMS = { status: STATUSES }.freeze

  belongs_to :property, optional: true
  belongs_to :api_token, optional: true

  validates :title, presence: true
  validates :status, inclusion: { in: STATUSES }
  validates :source, inclusion: { in: SOURCES }
  validates :subject_type, inclusion: { in: SUBJECT_TYPES }, allow_nil: true
  validate :subject_must_exist

  scope :pending, -> { where(status: "open") }
  scope :due_by, ->(date) { pending.where("due_on IS NOT NULL AND due_on <= ?", date) }

  def subject = subject_type && subject_id ? subject_type.constantize.find_by(id: subject_id) : nil
  def overdue?(today = Date.current) = status == "open" && due_on.present? && due_on < today
  def done! = update!(status: "done", completed_on: Date.current)

  def to_s = title

  private

  def subject_must_exist
    return if subject_type.blank? && subject_id.blank?

    errors.add(:subject_id, :invalid) if subject_type.blank? || subject_id.blank? || subject.nil?
  end
end
