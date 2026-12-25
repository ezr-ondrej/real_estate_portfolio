class CreateRentPayments < ActiveRecord::Migration[8.0]
  def change
    create_table :rent_payments do |t|
      t.references :rent_charge, null: false, foreign_key: true
      t.references :bank_transaction, foreign_key: true
      t.date :paid_on, null: false
      t.decimal :amount, precision: 14, scale: 2, null: false
      t.string :source, null: false, default: "manual" # manual | bank
      t.string :note
      t.timestamps
    end
  end
end
