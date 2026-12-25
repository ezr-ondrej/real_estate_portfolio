# Property value over time (own estimates, bank appraisals, ...). Replaces the single
# "market value" that was stored on the ROI assumptions: existing values are moved here.
class CreatePropertyValuations < ActiveRecord::Migration[8.0]
  def up
    create_table :property_valuations do |t|
      t.references :property, null: false, foreign_key: true
      t.date :valued_on, null: false
      t.decimal :value, precision: 14, scale: 2, null: false
      t.string :source, null: false, default: "own_estimate"
      t.string :note
      t.timestamps
    end
    add_index :property_valuations, %i[property_id valued_on]

    execute <<~SQL
      INSERT INTO property_valuations (property_id, valued_on, value, source, note, created_at, updated_at)
      SELECT property_id, updated_at::date, market_value, 'own_estimate', 'Moved from ROI assumptions', NOW(), NOW()
      FROM roi_assumptions
      WHERE market_value IS NOT NULL
    SQL

    remove_column :roi_assumptions, :market_value
  end

  def down
    add_column :roi_assumptions, :market_value, :decimal, precision: 14, scale: 2
    execute <<~SQL
      UPDATE roi_assumptions SET market_value = (
        SELECT v.value FROM property_valuations v
        WHERE v.property_id = roi_assumptions.property_id
        ORDER BY v.valued_on DESC, v.id DESC LIMIT 1)
    SQL
    drop_table :property_valuations
  end
end
