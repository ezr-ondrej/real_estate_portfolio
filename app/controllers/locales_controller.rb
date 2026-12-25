# Lets any signed-in user (including read-only accountants) switch their UI language.
class LocalesController < ApplicationController
  skip_before_action :require_writer

  def update
    current_user.update_columns(locale: params[:locale]) if User::LOCALES.include?(params[:locale])
    redirect_back fallback_location: root_path, status: :see_other
  end
end
