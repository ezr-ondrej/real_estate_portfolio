class RentAdjustmentsController < ResourcesController
  private

  def model = RentAdjustment
  def columns = %i[effective_on monthly_rent reason]
  def new_defaults = params.permit(:lease_id).to_h
  def field_defs
    [
      [ :lease_id, :collection, Lease.includes(:tenant, :property).order(start_date: :desc) ],
      [ :effective_on, :date ], [ :monthly_rent, :number ], [ :reason, :enum ], [ :note, :text ]
    ]
  end

  def after_save_path = lease_path(@record.lease_id)
  def after_destroy_path = lease_path(@record.lease_id)
  def cancel_path = @record.lease_id ? lease_path(@record.lease_id) : leases_path
end
