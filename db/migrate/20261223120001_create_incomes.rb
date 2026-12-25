class CreateIncomes < ActiveRecord::Migration[8.0]
  def change
    create_table :incomes do |t|
      t.references :property, null: false, foreign_key: true
      t.references :unit, foreign_key: true
      t.references :tenant, foreign_key: { to_table: :parties }
      t.string :category, null: false, default: "rent"
      t.date :received_on, null: false
      t.decimal :amount, precision: 14, scale: 2, null: false
      t.string :description
      t.timestamps
    end
    add_index :incomes, %i[property_id received_on]
  end
end
