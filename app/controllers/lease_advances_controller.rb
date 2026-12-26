class LeaseAdvancesController < ResourcesController
  private

  def model = LeaseAdvance
  def columns = %i[service_type effective_on monthly_amount]
  def new_defaults = params.permit(:lease_id).to_h
  def field_defs
    [
      [ :lease_id, :collection, Lease.includes(:tenant, :property).order(start_date: :desc) ],
      [ :service_type, :enum ], [ :effective_on, :date ], [ :monthly_amount, :number ], [ :note, :text ]
    ]
  end

  def after_save_path = lease_path(@record.lease_id)
  def after_destroy_path = lease_path(@record.lease_id)
  def cancel_path = @record.lease_id ? lease_path(@record.lease_id) : leases_path
end
