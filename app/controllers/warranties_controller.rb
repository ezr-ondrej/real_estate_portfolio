class WarrantiesController < ResourcesController
  private

  def model = Warranty
  def order_by = :expires_on
  def columns = %i[item expires_on]
  def new_defaults = params.permit(:project_id).to_h
  def field_defs
    [
      [ :project_id, :collection, Project.order(:name) ], [ :item, :text ],
      [ :contractor_id, :collection, Party.order(:name) ], [ :expires_on, :date ], [ :notes, :textarea ]
    ]
  end

  def after_save_path = project_path(@record.project_id)
  def cancel_path = @record.project_id ? project_path(@record.project_id) : projects_path
  def after_destroy_path = project_path(@record.project_id)
end
