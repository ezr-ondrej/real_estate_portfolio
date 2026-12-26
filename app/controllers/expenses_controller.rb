class ExpensesController < ResourcesController
  private

  def model = Expense
  def scope
    relation = Expense.includes(:property, :payee)
    params[:property_id].present? ? relation.where(property_id: params[:property_id]) : relation
  end
  def order_by = { incurred_on: :desc }
  def columns = %i[incurred_on property_id category amount payee_id]
  def new_defaults
    property = Property.find_by(id: params[:property_id])
    { property_id: property&.id, incurred_on: Date.current }.compact
  end
  def field_defs
    [
      [ :property_id, :collection, Property.order(:name) ], [ :unit_id, :collection, Unit.includes(:property).order(:name) ],
      [ :category, :enum ], [ :incurred_on, :date ], [ :amount, :number ], [ :vat_rate, :number ],
      [ :payee_id, :collection, Party.order(:name) ], [ :description, :text ]
    ]
  end
end
