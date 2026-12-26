class UtilityBillsController < ResourcesController
  private

  def model = UtilityBill
  def scope = UtilityBill.includes(utility_contract: %i[supplier property unit])
  def order_by = { period_end: :desc }
  def columns = %i[utility_contract_id period_start period_end amount balance settled_on]
  def new_defaults
    contract = UtilityContract.find_by(id: params[:utility_contract_id])
    last_end = contract&.billed_until
    { utility_contract_id: contract&.id, period_start: last_end ? last_end + 1 : contract&.start_date }.compact
  end
  def field_defs
    [
      [ :utility_contract_id, :collection, UtilityContract.includes(:supplier, :unit).order(:service_type) ],
      [ :period_start, :date ], [ :period_end, :date ], [ :amount, :number ], [ :vat_rate, :number ],
      [ :advances_paid, :number ], [ :consumption, :number ], [ :consumption_unit, :text ],
      [ :invoice_number, :text ], [ :issued_on, :date ], [ :due_on, :date ], [ :settled_on, :date ], [ :notes, :textarea ]
    ]
  end
end
