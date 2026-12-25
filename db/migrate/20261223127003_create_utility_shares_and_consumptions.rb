class CreateUtilitySharesAndConsumptions < ActiveRecord::Migration[8.0]
  def change
    create_table :utility_shares do |t| # fixed percentages per unit
      t.references :utility_contract, null: false, foreign_key: true
      t.references :unit, null: false, foreign_key: true
      t.decimal :share_percent, precision: 5, scale: 2, null: false
      t.timestamps
    end
    add_index :utility_shares, %i[utility_contract_id unit_id], unique: true, name: "index_utility_shares_on_contract_and_unit"

    create_table :utility_consumptions do |t| # sub-meter readings per unit for one bill
      t.references :utility_bill, null: false, foreign_key: true
      t.references :unit, null: false, foreign_key: true
      t.decimal :quantity, precision: 14, scale: 3, null: false
      t.timestamps
    end
    add_index :utility_consumptions, %i[utility_bill_id unit_id], unique: true, name: "index_utility_consumptions_on_bill_and_unit"
  end
end
