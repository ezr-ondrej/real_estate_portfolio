class CreateQuotes < ActiveRecord::Migration[8.0]
  def change
    create_table :quotes do |t|
      t.references :project, null: false, foreign_key: true
      t.references :budget_line, foreign_key: true
      t.references :contractor, null: false, foreign_key: { to_table: :parties }
      t.string :description
      t.decimal :amount, precision: 14, scale: 2, null: false # gross, incl. VAT
      t.decimal :vat_rate, precision: 5, scale: 2
      t.decimal :vat_amount, precision: 14, scale: 2
      t.date :received_on
      t.date :valid_until
      t.string :status, null: false, default: "requested"
      t.timestamps
    end
  end
end
