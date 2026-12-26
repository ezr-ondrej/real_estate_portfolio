class BudgetLine < ApplicationRecord
  include Auditable

  CATEGORIES = %w[design_permits demolition structural electrical plumbing heating_hvac windows_doors
                  flooring painting kitchen bathroom furnishing contingency other].freeze
  ENUMS = { category: CATEGORIES }.freeze

  belongs_to :project
  has_many :quotes, dependent: :nullify
  has_many :invoices, dependent: :nullify

  delegate :currency, to: :project, allow_nil: true

  validates :category, inclusion: { in: CATEGORIES }
  validates :planned_amount, numericality: { greater_than_or_equal_to: 0 }

  def label
    name = I18n.t("enums.budget_line.category.#{category}", default: category.to_s.humanize)
    [ name, description.presence ].compact.join(" – ")
  end

  def accepted_quotes_total = quotes.select { |q| q.status == "accepted" }.sum(&:amount)
  def invoiced_total = invoices.sum(&:amount)
  def paid_total = invoices.sum(&:paid_total)

  def to_s = "#{project} · #{label}"
end
