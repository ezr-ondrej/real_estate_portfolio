class CreateOwnerships < ActiveRecord::Migration[8.0]
  def change
    create_table :ownerships do |t|
      t.references :owner, null: false, foreign_key: true
      t.references :property, null: false, foreign_key: true
      t.decimal :share_percent, precision: 5, scale: 2, null: false, default: 100
      t.date :valid_from
      t.date :valid_to
      t.timestamps
    end
  end
end
