# One month's rent charge: see what paid it and pair further bank payments to it.
class RentChargesController < ApplicationController
  def show
    @charge = RentCharge.includes(:lease, rent_payments: :bank_transaction).find(params[:id])
    @candidate_groups = current_user.can_write? ? @charge.group_candidates(candidate_transactions(@charge)) : {}
  end

  def pair
    charge = RentCharge.find(params[:id])
    transaction = BankTransaction.find(params[:transaction_id])
    PaymentPairing.pair(transaction: transaction, lease: charge.lease, amounts: { charge => params[:amount] },
                        remember_account: params[:remember_account] == "1")
    redirect_to rent_charge_path(charge), notice: t("pairing.paired"), status: :see_other
  rescue PaymentPairing::Error => e
    redirect_to rent_charge_path(charge), alert: t("pairing.errors.#{e.code}"), status: :see_other
  end

  private

  # Unmatched payments, and payments of this lease that still have money left over.
  def candidate_transactions(charge)
    BankTransaction.where(status: %w[unmatched matched]).where("amount > 0").includes(:rent_payments).select do |t|
      t.unallocated.positive? && (t.matched_lease_id.nil? || t.matched_lease_id == charge.lease_id)
    end
  end
end
