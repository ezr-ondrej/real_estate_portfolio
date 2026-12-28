class ApplicationController < ActionController::Base
  include Authentication

  around_action :use_locale
  before_action :require_login
  before_action :require_writer, unless: :read_request?

  private

  def read_request? = request.get? || request.head?

  def use_locale(&action)
    candidates = [ params[:locale], current_user&.locale, session[:locale], I18n.default_locale ].map(&:to_s)
    locale = candidates.find { |l| I18n.available_locales.map(&:to_s).include?(l) }
    I18n.with_locale(locale, &action)
  end
end
