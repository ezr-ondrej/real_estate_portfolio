class CreateLoans < ActiveRecord::Migration[8.0]
  def change
    create_table :loans do |t|
      t.references :property, null: false, foreign_key: true
      t.references :lender, foreign_key: { to_table: :parties }
      t.string :kind, null: false, default: "mortgage"
      t.string :name, null: false
      t.string :loan_number
      t.decimal :principal, precision: 14, scale: 2, null: false # amount borrowed
      t.date :start_date, null: false # drawdown; first instalment is the following month
      t.date :end_date # final maturity
      t.decimal :interest_rate, precision: 6, scale: 3, null: false # % per year, current terms at start
      t.decimal :monthly_payment, precision: 14, scale: 2, null: false # full instalment (interest + principal)
      t.integer :payment_day, null: false, default: 1
      t.date :fixation_until # end of the current rate fixation
      t.decimal :balance_confirmed, precision: 14, scale: 2 # balance from a bank statement, corrects the estimate
      t.date :balance_confirmed_on
      t.text :notes
      t.timestamps
    end
  end
end
