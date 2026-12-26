# Incoming bank movements. Rows come from the statement import; here you pair them
# with rent charges by hand (one payment over several months, or several payments for one month).
class BankTransactionsController < ResourcesController
  before_action :require_writer # bank data is not shown to read-only users
  before_action :set_transaction, only: %i[pair unpair ignore restore]

  def pair
    lease = Lease.find(params[:lease_id])
    amounts = params.fetch(:amounts, ActionController::Parameters.new).to_unsafe_h
    charges = lease.rent_charges.where(id: amounts.keys).index_by { |c| c.id.to_s }
    selected = amounts.filter_map { |id, amount| [ charges[id], amount ] if charges[id] && amount.present? }.to_h

    PaymentPairing.pair(transaction: @transaction, lease: lease, amounts: selected,
                        remember_account: params[:remember_account] == "1")
    redirect_to bank_transaction_path(@transaction), notice: t("pairing.paired"), status: :see_other
  rescue PaymentPairing::Error => e
    redirect_to bank_transaction_path(@transaction, lease_id: params[:lease_id]),
                alert: t("pairing.errors.#{e.code}"), status: :see_other
  end

  def unpair
    PaymentPairing.unpair(@transaction)
    redirect_to bank_transaction_path(@transaction), notice: t("pairing.unpaired"), status: :see_other
  end

  def ignore
    PaymentPairing.unpair(@transaction)
    @transaction.update!(status: "ignored")
    redirect_to bank_transactions_path, notice: t("pairing.ignored"), status: :see_other
  end

  def restore
    @transaction.update!(status: "unmatched")
    PaymentMatcher.call(@transaction)
    redirect_to bank_transaction_path(@transaction), notice: t("pairing.restored"), status: :see_other
  end

  private

  def set_transaction = @transaction = BankTransaction.find(params[:id])

  def model = BankTransaction
  def scope
    relation = BankTransaction.includes(:matched_lease)
    BankTransaction::STATUSES.include?(params[:status]) ? relation.where(status: params[:status]) : relation
  end
  def order_by = { booked_on: :desc }
  def creatable? = false
  def columns = %i[booked_on amount counterparty_name variable_symbol status matched_lease_id]
  def field_defs
    [
      [ :booked_on, :date ], [ :amount, :number ], [ :currency, :text ], [ :counterparty_name, :text ],
      [ :counterparty_account, :text ], [ :variable_symbol, :text ], [ :message, :text ],
      [ :status, :enum ], [ :matched_lease_id, :collection, [] ]
    ]
  end
end
