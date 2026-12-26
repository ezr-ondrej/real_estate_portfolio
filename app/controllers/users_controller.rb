class UsersController < ResourcesController
  before_action :require_writer # accountants cannot even view the user list

  def destroy
    return redirect_to(users_path, alert: t("flash.cannot_delete_self"), status: :see_other) if params[:id].to_i == current_user.id

    super
  end

  private

  def model = User
  def columns = %i[name email role locale]
  def field_defs
    [ [ :name, :text ], [ :email, :email ], [ :role, :enum ], [ :locale, :enum ], [ :password, :password ] ]
  end

  def record_params
    attrs = super
    attrs.delete(:password) if attrs[:password].blank?
    attrs
  end
end
