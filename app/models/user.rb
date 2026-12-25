class User < ApplicationRecord
  include Auditable

  has_secure_password

  ROLES = %w[admin manager accountant].freeze
  LOCALES = %w[en cs].freeze
  ENUMS = { role: ROLES, locale: LOCALES }.freeze

  normalizes :email, with: ->(email) { email.strip.downcase }

  validates :name, presence: true
  validates :email, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :role, inclusion: { in: ROLES }
  validates :locale, inclusion: { in: LOCALES }
  validates :password, length: { minimum: 10 }, allow_nil: true

  # Admin and manager have identical permissions; accountant is read-only.
  def can_write?
    role.in?(%w[admin manager])
  end

  def to_s = name
end
