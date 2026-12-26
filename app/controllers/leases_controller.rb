class LeasesController < ResourcesController
  before_action :sync_charges, only: %i[index show]

  private

  def model = Lease
  def scope = Lease.includes(:property, :unit, :tenant)
  def order_by = { start_date: :desc }
  def columns = %i[tenant_id property_id unit_id monthly_rent start_date end_date]
  def new_defaults = params.permit(:property_id, :unit_id, :tenant_id).to_h
  def field_defs
    [
      [ :property_id, :collection, Property.order(:name) ], [ :unit_id, :collection, Unit.includes(:property).order(:name) ],
      [ :tenant_id, :collection, Party.order(:name) ],
      [ :start_date, :date ], [ :end_date, :date ],
      [ :monthly_rent, :number ], [ :service_charges, :number ], [ :occupants, :number ], [ :due_day, :number ],
      [ :variable_symbol, :text ], [ :tenant_account, :text ],
      [ :deposit_amount, :number ], [ :deposit_received_on, :date ], [ :notice_months, :number ],
      [ :indexation_type, :enum ], [ :indexation_percent, :number ], [ :indexation_month, :number ],
      [ :notes, :textarea ]
    ]
  end

  def permitted
    super + [ { advances_attributes: %i[id service_type effective_on monthly_amount note _destroy] } ]
  end

  def sync_charges = RentChargeGenerator.sync_all
end
