class UtilitySharesController < ResourcesController
  private

  def model = UtilityShare
  def columns = %i[unit_id share_percent]
  def new_defaults = params.permit(:utility_contract_id).to_h
  def field_defs
    [
      [ :utility_contract_id, :collection, UtilityContract.includes(:supplier).order(:service_type) ],
      [ :unit_id, :collection, Unit.includes(:property).order(:name) ], [ :share_percent, :number ]
    ]
  end

  def after_save_path = utility_contract_path(@record.utility_contract_id)
  def after_destroy_path = utility_contract_path(@record.utility_contract_id)
  def cancel_path = @record.utility_contract_id ? utility_contract_path(@record.utility_contract_id) : utility_contracts_path
end
