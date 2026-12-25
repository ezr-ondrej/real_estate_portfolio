class CreateUtilityAdvanceChanges < ActiveRecord::Migration[8.0]
  def change
    create_table :utility_advance_changes do |t|
      t.references :utility_contract, null: false, foreign_key: true
      t.date :effective_on, null: false # first day of the month the new advance applies from
      t.decimal :monthly_amount, precision: 14, scale: 2, null: false
      t.string :note
      t.timestamps
    end
    add_index :utility_advance_changes, %i[utility_contract_id effective_on], unique: true,
              name: "index_utility_advance_changes_on_contract_and_date"
  end
end
