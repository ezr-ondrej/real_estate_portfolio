# Public legal pages (no login): Google requires privacy policy and terms URLs to publish the OAuth app.
class PagesController < ApplicationController
  skip_before_action :require_login, :require_writer, raise: false
  helper_method :contact_email

  def privacy; end

  def terms; end

  private

  before_action { session[:locale] = params[:locale] if User::LOCALES.include?(params[:locale]) }

  # Set CONTACT_EMAIL in the env file; shown on both pages.
  def contact_email = ENV["CONTACT_EMAIL"].presence
end
