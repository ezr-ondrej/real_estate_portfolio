class UtilityAdvanceChangesController < ResourcesController
  private

  def model = UtilityAdvanceChange
  def columns = %i[effective_on monthly_amount note]
  def new_defaults = params.permit(:utility_contract_id).to_h
  def field_defs
    [
      [ :utility_contract_id, :collection, UtilityContract.includes(:supplier).order(:service_type) ],
      [ :effective_on, :date ], [ :monthly_amount, :number ], [ :note, :text ]
    ]
  end

  def after_save_path = utility_contract_path(@record.utility_contract_id)
  def after_destroy_path = utility_contract_path(@record.utility_contract_id)
  def cancel_path = @record.utility_contract_id ? utility_contract_path(@record.utility_contract_id) : utility_contracts_path
end
