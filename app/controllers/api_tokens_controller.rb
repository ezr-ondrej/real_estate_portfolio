# Admin-only management of AI agent tokens. A new token is shown exactly once.
class ApiTokensController < ApplicationController
  before_action :require_admin

  def index
    @tokens = ApiToken.includes(:created_by).order(created_at: :desc)
  end

  def new
    @token = ApiToken.new(role: "read")
  end

  def create
    @token, @plain = ApiToken.issue!(**token_params.to_h.symbolize_keys.merge(created_by: current_user))
    render :created, status: :created
  rescue ActiveRecord::RecordInvalid => e
    @token = e.record
    render :new, status: :unprocessable_entity
  end

  def destroy
    ApiToken.find(params[:id]).revoke!
    redirect_to api_tokens_path, notice: t("agent.revoked"), status: :see_other
  end

  private

  def require_admin
    return if current_user&.role == "admin"

    redirect_to root_path, alert: t("flash.not_authorized")
  end

  def token_params
    params.require(:api_token).permit(:name, :role, :expires_on).tap { |p| p[:expires_on] = nil if p[:expires_on].blank? }
  end
end
