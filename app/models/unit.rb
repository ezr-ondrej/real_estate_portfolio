class Unit < ApplicationRecord
  include Auditable

  STATUSES = %w[vacant occupied under_renovation owner_occupied].freeze
  ENUMS = { status: STATUSES }.freeze

  belongs_to :property
  has_many :projects, dependent: :nullify
  has_many :leases, dependent: :restrict_with_error
  has_many :incomes, dependent: :nullify
  has_many :expenses, dependent: :nullify
  has_many :utility_contracts, dependent: :restrict_with_error
  has_many :utility_arrangements, dependent: :destroy
  has_many :documents, as: :documentable, dependent: :destroy

  validates :name, presence: true, uniqueness: { scope: :property_id }
  validates :status, inclusion: { in: STATUSES }

  # A flat has just one unit, so its name would only repeat the property name.
  def to_s = property.nil? ? name.to_s : (property.apartment? ? property.name : "#{property.name} / #{name}")
end
