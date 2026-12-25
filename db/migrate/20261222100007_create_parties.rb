class CreateParties < ActiveRecord::Migration[8.0]
  def change
    create_table :parties do |t|
      t.string :kind, null: false, default: "person" # person | company
      t.string :name, null: false
      t.string :roles, array: true, null: false, default: [] # tenant, contractor, ...
      t.string :email
      t.string :phone
      t.string :address
      t.string :tax_id
      t.text :notes
      t.timestamps
    end
    add_index :parties, :roles, using: :gin
  end
end
