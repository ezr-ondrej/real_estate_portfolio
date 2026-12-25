class CreateRentCharges < ActiveRecord::Migration[8.0]
  def change
    create_table :rent_charges do |t|
      t.references :lease, null: false, foreign_key: true
      t.date :period_on, null: false # first day of the month the charge covers
      t.date :due_on, null: false
      t.decimal :rent_amount, precision: 14, scale: 2, null: false
      t.decimal :service_amount, precision: 14, scale: 2, null: false, default: 0
      t.timestamps
    end
    add_index :rent_charges, %i[lease_id period_on], unique: true
  end
end
