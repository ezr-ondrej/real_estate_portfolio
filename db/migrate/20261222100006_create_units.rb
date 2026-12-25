class CreateUnits < ActiveRecord::Migration[8.0]
  def change
    create_table :units do |t|
      t.references :property, null: false, foreign_key: true
      t.string :name, null: false
      t.decimal :area_m2, precision: 8, scale: 2
      t.integer :rooms
      t.string :status, null: false, default: "vacant"
      t.text :notes
      t.timestamps
    end
    add_index :units, %i[property_id name], unique: true
  end
end
