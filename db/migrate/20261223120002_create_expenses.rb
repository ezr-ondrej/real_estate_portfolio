class CreateExpenses < ActiveRecord::Migration[8.0]
  def change
    create_table :expenses do |t|
      t.references :property, null: false, foreign_key: true
      t.references :unit, foreign_key: true
      t.references :payee, foreign_key: { to_table: :parties }
      t.string :category, null: false, default: "other"
      t.date :incurred_on, null: false
      t.decimal :amount, precision: 14, scale: 2, null: false # gross, incl. VAT
      t.decimal :vat_rate, precision: 5, scale: 2
      t.decimal :vat_amount, precision: 14, scale: 2
      t.string :description
      t.timestamps
    end
    add_index :expenses, %i[property_id incurred_on]
  end
end
