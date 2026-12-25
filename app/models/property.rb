class Property < ApplicationRecord
  include Auditable

  TYPES = %w[apartment house land commercial other].freeze
  ENUMS = { property_type: TYPES }.freeze

  has_many :units, dependent: :restrict_with_error
  has_many :projects, dependent: :restrict_with_error
  has_many :leases, dependent: :restrict_with_error
  has_many :loans, dependent: :restrict_with_error
  has_many :valuations, class_name: "PropertyValuation", dependent: :destroy
  has_many :utility_contracts, dependent: :restrict_with_error
  has_many :utility_arrangements, dependent: :destroy
  has_many :incomes, dependent: :restrict_with_error
  has_many :expenses, dependent: :restrict_with_error
  has_one :roi_assumption, dependent: :destroy
  has_many :ownerships, dependent: :restrict_with_error
  has_many :owners, through: :ownerships
  has_many :documents, as: :documentable, dependent: :destroy

  before_validation :apply_ruleset_defaults
  before_destroy :remove_automatic_unit, prepend: true # must run before the units restriction below
  after_save :ensure_single_unit

  validates :name, :country, :currency, presence: true
  validates :property_type, inclusion: { in: TYPES }

  # Latest valuation up to `date` (nil if none has been entered).
  def valuation_on(date = Date.current)
    valuations.where("valued_on <= ?", date).order(:valued_on, :id).last
  end

  def apartment? = property_type == "apartment"

  # A flat has exactly one unit, which other records pick up automatically.
  def single_unit
    return nil unless apartment?

    all = units.limit(2).to_a
    all.first if all.size == 1
  end

  def current_ownerships(on = Date.current)
    ownerships.includes(:owner).select { |o| o.current?(on) }
  end

  # True when every current owner can reclaim VAT (e.g. a VAT-registered company).
  # Finance figures then use amounts excluding VAT.
  def vat_recoverable?
    current = current_ownerships
    current.any? && current.all? { |o| o.owner.vat_recoverable? }
  end

  def current_owners_label
    current_ownerships.map { |o| "#{o.owner.name} (#{o.share_percent.to_f.round(2)}%)" }.join(", ")
  end

  def to_s = name

  private

  def ensure_single_unit
    units.create!(name: name) if apartment? && units.none?
  end

  def remove_automatic_unit
    return unless apartment?

    units.each(&:destroy) # units still used by leases etc. refuse to go and block the delete
    units.reset
  end

  # Country and currency come from the jurisdiction ruleset, not from code.
  def apply_ruleset_defaults
    self.country = country.presence || "CZ"
    self.country = country.upcase
    self.currency = Ruleset.currency_for(country) if currency.blank?
  end
end
