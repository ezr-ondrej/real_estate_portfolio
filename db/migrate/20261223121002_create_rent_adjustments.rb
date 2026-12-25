class CreateRentAdjustments < ActiveRecord::Migration[8.0]
  def change
    create_table :rent_adjustments do |t|
      t.references :lease, null: false, foreign_key: true
      t.date :effective_on, null: false # first day of the month the new rent applies from
      t.decimal :monthly_rent, precision: 14, scale: 2, null: false
      t.string :reason, null: false, default: "agreement"
      t.string :note
      t.timestamps
    end
    add_index :rent_adjustments, %i[lease_id effective_on], unique: true
  end
end
