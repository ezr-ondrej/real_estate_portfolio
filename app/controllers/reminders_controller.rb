class RemindersController < ResourcesController
  def done
    @record = Reminder.find(params[:id])
    @record.done!
    redirect_back fallback_location: reminders_path, notice: t("flash.updated"), status: :see_other
  end

  private

  def model = Reminder
  def order_by = "status DESC, due_on ASC"
  def columns = %i[title due_on status property_id]
  def new_defaults = params.permit(:property_id, :due_on).to_h
  def field_defs
    [ [ :title, :text ], [ :due_on, :date ], [ :property_id, :collection, Property.order(:name) ], [ :status, :enum ], [ :body, :textarea ] ]
  end
end
