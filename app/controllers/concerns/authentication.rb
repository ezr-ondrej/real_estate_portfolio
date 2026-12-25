module Authentication
  extend ActiveSupport::Concern

  included do
    helper_method :current_user, :logged_in?
    before_action :set_current_user
  end

  private

  def current_user
    @current_user ||= User.find_by(id: session[:user_id]) if session[:user_id]
  end

  def logged_in? = current_user.present?

  def set_current_user
    Current.user = current_user
  end

  def require_login
    return if logged_in?

    redirect_to new_session_path, alert: t("flash.login_required")
  end

  # Admin and manager may change data; accountant is read-only.
  def require_writer
    return if current_user&.can_write?

    redirect_to root_path, alert: t("flash.not_authorized")
  end
end
