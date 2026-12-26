class PropertyValuationsController < ResourcesController
  private

  def model = PropertyValuation
  def order_by = { valued_on: :desc }
  def columns = %i[valued_on value source]
  def new_defaults = params.permit(:property_id).to_h.merge(valued_on: Date.current)
  def field_defs
    [
      [ :property_id, :collection, Property.order(:name) ], [ :valued_on, :date ],
      [ :value, :number ], [ :source, :enum ], [ :note, :text ]
    ]
  end

  def after_save_path = property_finance_path(@record.property_id)
  def after_destroy_path = property_finance_path(@record.property_id)
  def cancel_path = @record.property_id ? property_finance_path(@record.property_id) : finance_path
end
