class CreateWarranties < ActiveRecord::Migration[8.0]
  def change
    create_table :warranties do |t|
      t.references :project, null: false, foreign_key: true
      t.references :contractor, foreign_key: { to_table: :parties }
      t.string :item, null: false
      t.date :expires_on, null: false
      t.text :notes
      t.timestamps
    end
  end
end
