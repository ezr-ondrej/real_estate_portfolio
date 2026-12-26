# A tenancy contract. Rent charges are generated from it every month, so rent income
# is never typed in by hand; payments are then matched against those charges.
class Lease < ApplicationRecord
  include Auditable
  include AssumesSingleUnit

  INDEXATION_TYPES = %w[none fixed_percent cpi].freeze
  ENUMS = { indexation_type: INDEXATION_TYPES }.freeze

  belongs_to :property
  belongs_to :unit, optional: true
  belongs_to :tenant, class_name: "Party"
  has_many :rent_adjustments, dependent: :destroy
  has_many :rent_charges, dependent: :destroy
  has_many :advances, class_name: "LeaseAdvance", dependent: :destroy
  accepts_nested_attributes_for :advances, allow_destroy: true,
    reject_if: ->(attrs) { attrs["id"].blank? && attrs["monthly_amount"].blank? }
  has_many :settlements, class_name: "ServiceSettlement", dependent: :destroy
  has_many :bank_transactions, foreign_key: :matched_lease_id, dependent: :nullify
  has_many :documents, as: :documentable, dependent: :destroy

  delegate :currency, to: :property, allow_nil: true

  before_validation :normalize_identifiers

  validates :start_date, presence: true
  validates :monthly_rent, numericality: { greater_than: 0 }
  validates :service_charges, :deposit_amount, numericality: { greater_than_or_equal_to: 0 }
  validates :occupants, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :due_day, numericality: { only_integer: true, greater_than_or_equal_to: 1, less_than_or_equal_to: 28 }
  validates :notice_months, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :indexation_type, inclusion: { in: INDEXATION_TYPES }
  validates :indexation_percent, presence: true, numericality: { greater_than: 0, less_than_or_equal_to: 100 },
                                 if: -> { indexation_type == "fixed_percent" }
  validates :indexation_month, presence: true, numericality: { only_integer: true, in: 1..12 },
                               unless: -> { indexation_type == "none" }
  validates :variable_symbol, uniqueness: true, format: { with: /\A\d{1,10}\z/ }, allow_nil: true
  validate :end_after_start
  validate :unit_belongs_to_property

  after_save { RentChargeGenerator.sync(self) }

  BLANK_ADVANCE_ROWS = 4

  # Existing advances plus a few empty rows (pre-set to the lease start) for the edit form.
  def advance_rows
    existing = advances.sort_by { |a| [ a.effective_on || Date.new(1900), a.service_type.to_s ] }
    blanks = Array.new(BLANK_ADVANCE_ROWS) { advances.build(effective_on: start_date&.beginning_of_month) }
    existing.reject(&:new_record?) + advances.select(&:new_record?).reject { |a| blanks.include?(a) } + blanks
  end

  scope :active_on, ->(date) { where("start_date <= ? AND (end_date IS NULL OR end_date >= ?)", date, date) }

  def active?(on = Date.current) = start_date <= on && (end_date.nil? || end_date >= on)

  # Rent applying to the month containing `date` (base rent, or the latest adjustment up to then).
  def rent_on(date)
    month = date.beginning_of_month
    rent_adjustments.where("effective_on <= ?", month).order(:effective_on).last&.monthly_rent || monthly_rent
  end

  # Monthly service-charge advances in force for the month containing `date`, by service type.
  # Itemised advances (heating, water, ...) win; otherwise the single lump `service_charges` amount ("all").
  def advance_lines_on(date)
    month = date.beginning_of_month
    if advances.exists?
      advances.where("effective_on <= ?", month).order(:effective_on).group_by(&:service_type)
              .transform_values { |rows| rows.last.monthly_amount }
    else
      service_charges.positive? ? { "all" => service_charges } : {}
    end
  end

  def service_amount_on(date) = advance_lines_on(date).values.sum
  def itemised_advances? = advances.exists?

  # First indexation is never earlier than 12 months after the lease starts.
  def first_indexation_date
    return nil if indexation_type == "none" || indexation_month.blank?

    earliest = start_date.beginning_of_month.next_year
    date = Date.new(start_date.year, indexation_month, 1)
    date = date.next_year while date < earliest
    date
  end

  def next_indexation_on(today = Date.current)
    date = first_indexation_date
    return nil unless date

    date = date.next_year while date <= today
    end_date && date > end_date ? nil : date
  end

  # Accounts the tenant pays from (comma, semicolon or line separated).
  def payer_accounts = tenant_account.to_s.split(/[,;\n]+/).map(&:strip).reject(&:blank?)

  def arrears(today = Date.current)
    rent_charges.includes(:rent_payments).select { |c| c.status(today) == "overdue" }.sum(&:outstanding)
  end

  def to_s = "#{tenant} – #{unit || property}"

  private

  def normalize_identifiers
    self.variable_symbol = variable_symbol.to_s.strip.presence
    self.tenant_account = tenant_account.to_s.strip.presence
  end

  def end_after_start
    errors.add(:end_date, :before_start) if end_date && start_date && end_date < start_date
  end

  def unit_belongs_to_property
    errors.add(:unit_id, :invalid) if unit && property && unit.property_id != property_id
  end
end
