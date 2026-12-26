class LoanTermsController < ResourcesController
  private

  def model = LoanTerm
  def columns = %i[effective_on interest_rate monthly_payment]
  def new_defaults
    loan = Loan.find_by(id: params[:loan_id])
    { loan_id: loan&.id, interest_rate: loan&.current_rate, monthly_payment: loan&.terms_on(Date.current)&.dig(:payment) }.compact
  end
  def field_defs
    [
      [ :loan_id, :collection, Loan.order(:name) ], [ :effective_on, :date ],
      [ :interest_rate, :number ], [ :monthly_payment, :number ], [ :note, :text ]
    ]
  end

  def after_save_path = loan_path(@record.loan_id)
  def after_destroy_path = loan_path(@record.loan_id)
  def cancel_path = @record.loan_id ? loan_path(@record.loan_id) : loans_path
end
