class CreateUtilityArrangements < ActiveRecord::Migration[8.0]
  def change
    # "Nobody in my name supplies this": the tenant handles the service, or it does not exist.
    create_table :utility_arrangements do |t|
      t.references :property, null: false, foreign_key: true
      t.references :unit, foreign_key: true # empty = the whole property
      t.string :service_type, null: false
      t.string :handled_by, null: false, default: "tenant"
      t.text :note
      t.timestamps
    end
    add_index :utility_arrangements, %i[property_id unit_id service_type], unique: true, name: "index_utility_arrangements_unique"
  end
end
