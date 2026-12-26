class Quote < ApplicationRecord
  include Auditable
  include VatAmounts

  STATUSES = %w[requested received accepted rejected].freeze
  ENUMS = { status: STATUSES }.freeze

  belongs_to :project
  belongs_to :budget_line, optional: true
  belongs_to :contractor, class_name: "Party"
  has_many :documents, as: :documentable, dependent: :destroy

  delegate :currency, to: :project, allow_nil: true

  validates :status, inclusion: { in: STATUSES }
  validates :amount, numericality: { greater_than_or_equal_to: 0 }
  validate :budget_line_in_same_project

  def to_s = [ contractor&.name, description.presence ].compact.join(" – ")

  private

  def budget_line_in_same_project
    errors.add(:budget_line_id, :invalid) if budget_line && budget_line.project_id != project_id
  end
end
