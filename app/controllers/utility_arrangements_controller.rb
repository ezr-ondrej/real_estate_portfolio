# One-click "the tenant handles this" / "not applicable" markers from the property's utilities grid.
class UtilityArrangementsController < ResourcesController
  private

  def model = UtilityArrangement
  def columns = %i[service_type handled_by unit_id]
  def new_defaults = params.permit(:property_id, :unit_id, :service_type, :handled_by).to_h
  def field_defs
    [
      [ :property_id, :collection, Property.order(:name) ], [ :unit_id, :collection, Unit.includes(:property).order(:name) ],
      [ :service_type, :enum ], [ :handled_by, :enum ], [ :note, :text ]
    ]
  end

  def after_save_path = property_path(@record.property_id, anchor: "utilities")
  def after_destroy_path = property_path(@record.property_id, anchor: "utilities")
  def cancel_path = @record.property_id ? property_path(@record.property_id, anchor: "utilities") : properties_path
end
