class UtilityConsumptionsController < ResourcesController
  private

  def model = UtilityConsumption
  def columns = %i[unit_id quantity]
  def new_defaults = params.permit(:utility_bill_id).to_h
  def field_defs
    [
      [ :utility_bill_id, :collection, UtilityBill.includes(utility_contract: :supplier).order(period_end: :desc) ],
      [ :unit_id, :collection, Unit.includes(:property).order(:name) ], [ :quantity, :number ]
    ]
  end

  def after_save_path = utility_bill_path(@record.utility_bill_id)
  def after_destroy_path = utility_bill_path(@record.utility_bill_id)
  def cancel_path = @record.utility_bill_id ? utility_bill_path(@record.utility_bill_id) : utility_bills_path
end
