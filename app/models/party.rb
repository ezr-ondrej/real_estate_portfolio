# Any person or company you deal with: tenants, contractors, the manager, lenders...
class Party < ApplicationRecord
  include Auditable

  KINDS = %w[person company].freeze
  ROLES = %w[tenant contractor manager accountant lender insurer other].freeze
  ENUMS = { kind: KINDS, roles: ROLES }.freeze

  has_many :loans, foreign_key: :lender_id, dependent: :nullify
  has_many :utility_contracts, foreign_key: :supplier_id, dependent: :restrict_with_error
  has_many :leases, foreign_key: :tenant_id, dependent: :restrict_with_error
  has_many :quotes, foreign_key: :contractor_id, dependent: :restrict_with_error
  has_many :invoices, foreign_key: :contractor_id, dependent: :restrict_with_error
  has_many :warranties, foreign_key: :contractor_id, dependent: :nullify
  has_many :incomes, foreign_key: :tenant_id, dependent: :nullify
  has_many :expenses, foreign_key: :payee_id, dependent: :nullify
  has_many :documents, as: :documentable, dependent: :destroy

  before_validation { self.roles = Array(roles).reject(&:blank?) }

  validates :name, presence: true
  validates :kind, inclusion: { in: KINDS }
  validate { errors.add(:roles, :inclusion) unless (roles - ROLES).empty? }

  def to_s = name
end
