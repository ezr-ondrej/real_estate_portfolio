class CreateUtilityContracts < ActiveRecord::Migration[8.0]
  def change
    create_table :utility_contracts do |t|
      t.references :property, null: false, foreign_key: true
      t.references :unit, foreign_key: true
      t.references :supplier, null: false, foreign_key: { to_table: :parties }
      t.string :service_type, null: false, default: "electricity"
      t.string :contract_number # customer / contract / meter reference at the supplier
      t.date :start_date, null: false
      t.date :end_date
      t.decimal :monthly_advance, precision: 14, scale: 2, null: false, default: 0 # what you pay the supplier each month
      t.integer :billing_month # month the yearly bill usually arrives (1-12)
      t.boolean :rechargeable, null: false, default: true # resold to the tenant
      t.text :notes
      t.timestamps
    end
  end
end
