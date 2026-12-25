class CreateLeases < ActiveRecord::Migration[8.0]
  def change
    create_table :leases do |t|
      t.references :property, null: false, foreign_key: true
      t.references :unit, foreign_key: true
      t.references :tenant, null: false, foreign_key: { to_table: :parties }
      t.date :start_date, null: false
      t.date :end_date # nil = indefinite
      t.decimal :monthly_rent, precision: 14, scale: 2, null: false
      t.decimal :service_charges, precision: 14, scale: 2, null: false, default: 0 # monthly advance for utilities
      t.integer :due_day, null: false, default: 1
      t.string :variable_symbol # matches incoming bank payments to this lease
      t.string :tenant_account # tenant's bank account, secondary matching key
      t.decimal :deposit_amount, precision: 14, scale: 2, null: false, default: 0
      t.date :deposit_received_on
      t.integer :notice_months, null: false, default: 3
      t.string :indexation_type, null: false, default: "none" # none | fixed_percent | cpi
      t.decimal :indexation_percent, precision: 5, scale: 2
      t.integer :indexation_month # 1..12, month in which rent is indexed each year
      t.text :notes
      t.timestamps
    end
    add_index :leases, :variable_symbol, unique: true
  end
end
