class AuditLog < ApplicationRecord
  belongs_to :user, optional: true
  belongs_to :api_token, optional: true # set when an AI agent made the change

  def actor = api_token ? "#{api_token.name} (agent)" : user&.name
end
