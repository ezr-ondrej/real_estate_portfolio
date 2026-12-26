class LoansController < ResourcesController
  private

  def model = Loan
  def scope = Loan.includes(:property, :lender)
  def columns = %i[name property_id lender_id principal interest_rate monthly_payment current_balance]
  def new_defaults = params.permit(:property_id).to_h.merge(start_date: Date.current)
  def field_defs
    [
      [ :property_id, :collection, Property.order(:name) ], [ :kind, :enum ], [ :name, :text ],
      [ :lender_id, :collection, Party.order(:name) ], [ :loan_number, :text ],
      [ :principal, :number ], [ :start_date, :date ], [ :end_date, :date ],
      [ :interest_rate, :number ], [ :monthly_payment, :number ], [ :payment_day, :number ], [ :fixation_until, :date ],
      [ :balance_confirmed, :number ], [ :balance_confirmed_on, :date ], [ :notes, :textarea ]
    ]
  end
end
