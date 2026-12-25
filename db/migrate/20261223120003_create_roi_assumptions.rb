class CreateRoiAssumptions < ActiveRecord::Migration[8.0]
  def change
    create_table :roi_assumptions do |t|
      t.references :property, null: false, foreign_key: true, index: { unique: true }
      t.decimal :market_value, precision: 14, scale: 2
      t.decimal :expected_monthly_rent, precision: 14, scale: 2
      t.decimal :occupancy_pct, precision: 5, scale: 2, null: false, default: 100
      t.decimal :expected_annual_expenses, precision: 14, scale: 2
      t.decimal :rent_growth_pct, precision: 5, scale: 2, null: false, default: 0
      t.decimal :expense_growth_pct, precision: 5, scale: 2, null: false, default: 0
      t.decimal :appreciation_pct, precision: 5, scale: 2, null: false, default: 0
      t.decimal :selling_cost_pct, precision: 5, scale: 2, null: false, default: 0
      t.integer :horizon_years, null: false, default: 10
      t.timestamps
    end
  end
end
