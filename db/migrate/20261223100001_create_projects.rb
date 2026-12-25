class CreateProjects < ActiveRecord::Migration[8.0]
  def change
    create_table :projects do |t|
      t.references :property, null: false, foreign_key: true
      t.references :unit, foreign_key: true
      t.string :name, null: false
      t.string :status, null: false, default: "planned"
      t.text :scope
      t.date :start_date
      t.date :target_end_date
      t.date :actual_end_date
      t.text :notes
      t.timestamps
    end
  end
end
