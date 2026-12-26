class PaymentsController < ResourcesController
  private

  def model = Payment
  def columns = %i[invoice_id paid_on amount]
  def new_defaults
    invoice = Invoice.find_by(id: params[:invoice_id])
    { invoice_id: invoice&.id, paid_on: Date.current, amount: invoice&.payable_now }.compact
  end
  def field_defs
    [ [ :invoice_id, :collection, Invoice.includes(:project, :contractor).order(created_at: :desc) ],
     [ :paid_on, :date ], [ :amount, :number ], [ :note, :text ] ]
  end

  def after_save_path = invoice_path(@record.invoice_id)
  def cancel_path = @record.invoice_id ? invoice_path(@record.invoice_id) : invoices_path
  def after_destroy_path = invoice_path(@record.invoice_id)
end
