class CreateServiceSettlements < ActiveRecord::Migration[8.0]
  def change
    create_table :service_settlements do |t|
      t.references :lease, null: false, foreign_key: true
      t.date :period_start, null: false
      t.date :period_end, null: false
      t.string :status, null: false, default: "draft" # draft | issued | settled
      t.date :issued_on
      t.date :settled_on # tenant paid the difference / you refunded it
      t.jsonb :details, null: false, default: [] # snapshot of the bills behind the numbers
      t.text :notes
      t.timestamps
    end

    create_table :service_settlement_lines do |t|
      t.references :service_settlement, null: false, foreign_key: true
      t.string :service_type, null: false # a utility service type, or "all" for a lump-sum lease
      t.decimal :cost, precision: 14, scale: 2, null: false, default: 0 # tenant's share of the real cost
      t.decimal :advances_charged, precision: 14, scale: 2, null: false, default: 0
      t.decimal :advances_paid, precision: 14, scale: 2, null: false, default: 0
      t.boolean :estimated, null: false, default: false # includes months without a supplier bill
      t.string :note
      t.timestamps
    end
  end
end
