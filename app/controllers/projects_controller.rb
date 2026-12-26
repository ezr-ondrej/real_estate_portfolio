class ProjectsController < ResourcesController
  private

  def model = Project
  def scope = Project.includes(:property)
  def columns = %i[name property_id status start_date target_end_date]
  def new_defaults = params.permit(:property_id, :unit_id).to_h
  def field_defs
    [
      [ :property_id, :collection, Property.order(:name) ], [ :unit_id, :collection, Unit.includes(:property).order(:name) ],
      [ :name, :text ], [ :status, :enum ], [ :scope, :textarea ],
      [ :start_date, :date ], [ :target_end_date, :date ], [ :actual_end_date, :date ], [ :notes, :textarea ]
    ]
  end
end
