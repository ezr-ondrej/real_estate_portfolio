# A supply contract in your name (electricity, gas, water, ...). You pay monthly advances,
# the supplier bills the real cost once a year, and usually the cost is passed on to the tenant.
class UtilityContract < ApplicationRecord
  include Auditable
  include AssumesSingleUnit

  SERVICE_TYPES = %w[electricity gas water_sewage heating hot_water waste internet_tv
                     building_fund building_services other].freeze
  MANDATORY_SERVICES = %w[electricity waste water_sewage gas].freeze
  OPTIONAL_SERVICES = %w[heating hot_water].freeze # only when supplied centrally
  ALLOCATION_METHODS = %w[area persons equal fixed_percent meter].freeze
  ENUMS = { service_type: SERVICE_TYPES, allocation_method: ALLOCATION_METHODS }.freeze

  belongs_to :property
  belongs_to :unit, optional: true
  belongs_to :supplier, class_name: "Party"
  has_many :advance_changes, class_name: "UtilityAdvanceChange", dependent: :destroy
  has_many :bills, class_name: "UtilityBill", dependent: :restrict_with_error
  has_many :shares, class_name: "UtilityShare", dependent: :destroy
  has_many :documents, as: :documentable, dependent: :destroy

  delegate :currency, to: :property, allow_nil: true

  validates :service_type, inclusion: { in: SERVICE_TYPES }
  validates :allocation_method, inclusion: { in: ALLOCATION_METHODS }
  validates :start_date, presence: true
  validates :monthly_advance, numericality: { greater_than_or_equal_to: 0 }
  validates :billing_month, numericality: { only_integer: true, in: 1..12 }, allow_nil: true
  validate :end_after_start
  validate :unit_belongs_to_property

  def active_on?(date = Date.current) = start_date <= date && (end_date.nil? || end_date >= date)

  # Advance in force for the month containing `date`.
  def advance_on(date)
    month = date.beginning_of_month
    change = if advance_changes.loaded? # preloaded lists avoid one query per month
      advance_changes.select { |c| c.effective_on <= month }.max_by(&:effective_on)
    else
      advance_changes.where("effective_on <= ?", month).order(:effective_on).last
    end
    change&.monthly_amount || monthly_advance
  end

  def current_advance = advance_on(Date.current)
  def billed_until = bills.loaded? ? bills.map(&:period_end).max : bills.maximum(:period_end)

  # No bill for more than 13 months since the later of the last bill and the contract start.
  def bill_missing?(today = Date.current)
    last = billed_until || start_date
    (end_date.nil? || end_date > last) && last < today.prev_month(13)
  end

  def label = I18n.t("enums.utility_contract.service_type.#{service_type}", default: service_type.to_s.humanize)
  def to_s = [ label, supplier&.name, (unit&.name unless property&.apartment?) ].compact.join(" – ")

  private

  def end_after_start
    errors.add(:end_date, :before_start) if end_date && start_date && end_date < start_date
  end

  def unit_belongs_to_property
    errors.add(:unit_id, :invalid) if unit && property && unit.property_id != property_id
  end
end
