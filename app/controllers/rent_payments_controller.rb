# Manual payment on a rent charge (for rent that did not arrive through the bank).
class RentPaymentsController < ResourcesController
  private

  def model = RentPayment
  def columns = %i[rent_charge_id paid_on amount source]
  def new_defaults
    charge = RentCharge.find_by(id: params[:rent_charge_id])
    { rent_charge_id: charge&.id, paid_on: Date.current, amount: charge&.outstanding }.compact
  end
  def field_defs
    [
      [ :rent_charge_id, :collection, RentCharge.includes(lease: :tenant).order(due_on: :desc) ],
      [ :paid_on, :date ], [ :amount, :number ], [ :note, :text ]
    ]
  end

  def after_save_path = lease_path(@record.rent_charge.lease_id)
  def after_destroy_path = lease_path(@record.rent_charge.lease_id)
  def cancel_path = @record.rent_charge ? lease_path(@record.rent_charge.lease_id) : leases_path
end
