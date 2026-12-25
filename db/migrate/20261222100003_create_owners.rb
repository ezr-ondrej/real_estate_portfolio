class CreateOwners < ActiveRecord::Migration[8.0]
  def change
    create_table :owners do |t|
      t.string :kind, null: false, default: "individual" # individual | company
      t.string :name, null: false
      t.string :tax_id
      t.string :country, null: false, default: "CZ"
      t.boolean :vat_recoverable, null: false, default: false
      t.text :notes
      t.timestamps
    end
  end
end
