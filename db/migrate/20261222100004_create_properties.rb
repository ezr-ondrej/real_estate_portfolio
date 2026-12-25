class CreateProperties < ActiveRecord::Migration[8.0]
  def change
    create_table :properties do |t|
      t.string :name, null: false
      t.string :property_type, null: false, default: "apartment"
      t.string :address_line
      t.string :postal_code
      t.string :city
      t.string :country, null: false, default: "CZ"
      t.string :currency, null: false
      t.date :purchase_date
      t.decimal :purchase_price, precision: 14, scale: 2
      t.text :notes
      t.timestamps
    end
  end
end
