class CreateLeaseAdvances < ActiveRecord::Migration[8.0]
  def change
    # Itemised monthly service-charge advances a tenant pays (heating, water, ...).
    # A lease without rows here uses the single lump `service_charges` amount instead.
    create_table :lease_advances do |t|
      t.references :lease, null: false, foreign_key: true
      t.string :service_type, null: false
      t.date :effective_on, null: false # first day of the month the amount applies from
      t.decimal :monthly_amount, precision: 14, scale: 2, null: false
      t.string :note
      t.timestamps
    end
    add_index :lease_advances, %i[lease_id service_type effective_on], unique: true,
              name: "index_lease_advances_on_lease_type_and_date"
  end
end
