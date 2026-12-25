class SessionsController < ApplicationController
  skip_before_action :require_login, :require_writer, raise: false
  rate_limit to: 10, within: 3.minutes, only: :create,
             with: -> { redirect_to new_session_path, alert: t("flash.too_many_attempts") }

  def new
    session[:locale] = params[:locale] if User::LOCALES.include?(params[:locale])
  end

  def create
    user = User.find_by(email: params[:email].to_s.strip.downcase)
    if user&.authenticate(params[:password].to_s)
      reset_session
      session[:user_id] = user.id
      redirect_to root_path, notice: t("flash.signed_in")
    else
      flash.now[:alert] = t("flash.invalid_login")
      render :new, status: :unprocessable_entity
    end
  end

  def destroy
    reset_session
    redirect_to new_session_path, notice: t("flash.signed_out"), status: :see_other
  end
end
