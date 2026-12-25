class Owner < ApplicationRecord
  include Auditable

  KINDS = %w[individual company].freeze
  ENUMS = { kind: KINDS }.freeze

  has_many :ownerships, dependent: :restrict_with_error
  has_many :properties, through: :ownerships
  has_many :documents, as: :documentable, dependent: :destroy

  validates :name, :country, presence: true
  validates :kind, inclusion: { in: KINDS }

  def company? = kind == "company"

  def to_s = name
end
