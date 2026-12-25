class CreatePayments < ActiveRecord::Migration[8.0]
  def change
    create_table :payments do |t|
      t.references :invoice, null: false, foreign_key: true
      t.date :paid_on, null: false
      t.decimal :amount, precision: 14, scale: 2, null: false
      t.string :note
      t.timestamps
    end
  end
end
