class UnitsController < ResourcesController
  private

  def model = Unit
  def scope = Unit.includes(:property)
  def order_by = :name
  def columns = %i[name property_id status area_m2 rooms]
  def new_defaults = params.permit(:property_id).to_h
  def after_save_path = property_path(@record.property_id)
  def after_destroy_path = property_path(@record.property_id)
  def cancel_path = @record.property_id ? property_path(@record.property_id) : properties_path

  def field_defs
    [
      [ :property_id, :collection, Property.order(:name) ], [ :name, :text ], [ :status, :enum ],
      [ :area_m2, :number ], [ :rooms, :number ], [ :notes, :textarea ]
    ]
  end
end
