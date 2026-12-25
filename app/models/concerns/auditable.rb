# Writes an AuditLog row for every create / update / destroy.
module Auditable
  extend ActiveSupport::Concern

  SKIPPED = %w[password_digest token_digest created_at updated_at].freeze

  included do
    after_create  { write_audit("create", attributes.except(*SKIPPED)) }
    after_update  do
      changes = saved_changes.except(*SKIPPED)
      write_audit("update", changes) if changes.any?
    end
    after_destroy { write_audit("destroy", attributes.except(*SKIPPED)) }
  end

  private

  def write_audit(action, data)
    AuditLog.create!(
      user: Current.user,
      api_token: Current.api_token,
      auditable_type: self.class.name,
      auditable_id: id,
      action: action,
      data: data
    )
  end
end
