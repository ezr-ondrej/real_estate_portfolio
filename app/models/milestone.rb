class Milestone < ApplicationRecord
  include Auditable

  STATUSES = %w[pending in_progress done delayed].freeze
  ENUMS = { status: STATUSES }.freeze

  belongs_to :project
  belongs_to :depends_on, class_name: "Milestone", optional: true

  validates :name, presence: true
  validates :status, inclusion: { in: STATUSES }
  validate :end_not_before_start
  validate :dependency_valid

  def late?(today = Date.current)
    return actual_end > planned_end if actual_end && planned_end

    status != "done" && planned_end.present? && planned_end < today
  end

  def to_s = name

  private

  def end_not_before_start
    errors.add(:planned_end, :before_start) if planned_start && planned_end && planned_end < planned_start
  end

  def dependency_valid
    return unless depends_on

    errors.add(:depends_on_id, :invalid) if depends_on_id == id || depends_on.project_id != project_id
  end
end
