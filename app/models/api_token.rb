# Access token for an AI agent talking to the MCP endpoint. "read" tokens can look at and calculate
# things; "draft" tokens can additionally create drafts (settlement drafts, project plans, reminders).
# Neither can issue, settle, edit or delete anything. Only a digest of the token is stored.
class ApiToken < ApplicationRecord
  include Auditable

  ROLES = %w[read draft].freeze
  ENUMS = { role: ROLES }.freeze
  PREFIX = "rep_".freeze

  belongs_to :created_by, class_name: "User", optional: true
  has_many :audit_logs, dependent: :nullify
  has_many :reminders, dependent: :nullify

  validates :name, presence: true
  validates :role, inclusion: { in: ROLES }

  scope :active, -> { where(revoked_at: nil).where("expires_on IS NULL OR expires_on >= ?", Date.current) }

  # Creates a token and returns [record, plain_token]. The plain token cannot be recovered later.
  def self.issue!(name:, role: "read", created_by: nil, expires_on: nil)
    plain = PREFIX + SecureRandom.urlsafe_base64(32)
    record = create!(name: name, role: role, created_by: created_by, expires_on: expires_on,
                     token_digest: digest(plain), token_prefix: plain.first(PREFIX.size + 6))
    [ record, plain ]
  end

  def self.digest(plain) = Digest::SHA256.hexdigest(plain.to_s)

  # The active token matching `plain`, or nil.
  def self.authenticate(plain)
    return nil if plain.blank?

    active.find_by(token_digest: digest(plain))
  end

  def can_draft? = role == "draft"
  def revoked? = revoked_at.present?
  def revoke! = update!(revoked_at: Time.current)

  def status
    return "revoked" if revoked?
    return "expired" if expires_on && expires_on < Date.current

    "active"
  end

  # Records use without writing on every request.
  def touch_used!
    update_column(:last_used_at, Time.current) if last_used_at.nil? || last_used_at < 5.minutes.ago
  end

  def to_s = name
end
