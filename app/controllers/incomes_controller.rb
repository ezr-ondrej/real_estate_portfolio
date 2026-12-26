class IncomesController < ResourcesController
  private

  def model = Income
  def scope
    relation = Income.includes(:property, :tenant)
    params[:property_id].present? ? relation.where(property_id: params[:property_id]) : relation
  end
  def order_by = { received_on: :desc }
  def columns = %i[received_on property_id category amount tenant_id]
  def new_defaults = params.permit(:property_id).to_h.merge(received_on: Date.current)
  def field_defs
    [
      [ :property_id, :collection, Property.order(:name) ], [ :unit_id, :collection, Unit.includes(:property).order(:name) ],
      [ :category, :enum ], [ :received_on, :date ], [ :amount, :number ],
      [ :tenant_id, :collection, Party.order(:name) ], [ :description, :text ]
    ]
  end
end
