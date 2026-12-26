class UtilityContractsController < ResourcesController
  private

  def model = UtilityContract
  def scope = UtilityContract.includes(:property, :unit, :supplier)
  def order_by = :service_type
  def columns = %i[service_type supplier_id property_id unit_id monthly_advance rechargeable]
  def new_defaults = params.permit(:property_id, :unit_id, :service_type).to_h
  def field_defs
    [
      [ :property_id, :collection, Property.order(:name) ], [ :unit_id, :collection, Unit.includes(:property).order(:name) ],
      [ :service_type, :enum ], [ :supplier_id, :collection, Party.order(:name) ], [ :contract_number, :text ],
      [ :start_date, :date ], [ :end_date, :date ], [ :monthly_advance, :number ], [ :billing_month, :number ],
      [ :rechargeable, :boolean ], [ :allocation_method, :enum ], [ :notes, :textarea ]
    ]
  end
end
