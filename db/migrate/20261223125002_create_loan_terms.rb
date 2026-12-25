class CreateLoanTerms < ActiveRecord::Migration[8.0]
  def change
    create_table :loan_terms do |t|
      t.references :loan, null: false, foreign_key: true
      t.date :effective_on, null: false # first day of the month the new terms apply from
      t.decimal :interest_rate, precision: 6, scale: 3, null: false
      t.decimal :monthly_payment, precision: 14, scale: 2, null: false
      t.string :note
      t.timestamps
    end
    add_index :loan_terms, %i[loan_id effective_on], unique: true
  end
end
