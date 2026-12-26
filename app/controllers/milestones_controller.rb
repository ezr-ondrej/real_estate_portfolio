class MilestonesController < ResourcesController
  private

  def model = Milestone
  def columns = %i[name planned_start planned_end status]
  def new_defaults = params.permit(:project_id).to_h
  def field_defs
    [
      [ :project_id, :collection, Project.order(:name) ], [ :name, :text ],
      [ :planned_start, :date ], [ :planned_end, :date ], [ :actual_end, :date ], [ :status, :enum ],
      [ :depends_on_id, :collection, Milestone.includes(:project).order(:name) ], [ :notes, :textarea ]
    ]
  end

  def after_save_path = project_path(@record.project_id)
  def cancel_path = @record.project_id ? project_path(@record.project_id) : projects_path
  def after_destroy_path = project_path(@record.project_id)
end
