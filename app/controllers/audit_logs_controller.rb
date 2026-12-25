class AuditLogsController < ApplicationController
  before_action :require_writer

  def index
    @logs = AuditLog.includes(:user, :api_token).order(created_at: :desc).limit(200)
  end
end
