class CreateUtilityBills < ActiveRecord::Migration[8.0]
  def change
    create_table :utility_bills do |t|
      t.references :utility_contract, null: false, foreign_key: true
      t.date :period_start, null: false
      t.date :period_end, null: false
      t.decimal :amount, precision: 14, scale: 2, null: false # real cost for the period, incl. VAT
      t.decimal :vat_rate, precision: 5, scale: 2
      t.decimal :vat_amount, precision: 14, scale: 2
      t.decimal :advances_paid, precision: 14, scale: 2, null: false # advances paid in the period
      t.decimal :consumption, precision: 14, scale: 3
      t.string :consumption_unit
      t.string :invoice_number
      t.date :issued_on
      t.date :due_on
      t.date :settled_on # when the difference was paid or refunded
      t.text :notes
      t.timestamps
    end
  end
end
