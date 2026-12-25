class CreateBudgetLines < ActiveRecord::Migration[8.0]
  def change
    create_table :budget_lines do |t|
      t.references :project, null: false, foreign_key: true
      t.string :category, null: false, default: "other"
      t.string :description
      t.decimal :planned_amount, precision: 14, scale: 2, null: false, default: 0 # gross, incl. VAT
      t.timestamps
    end
  end
end
