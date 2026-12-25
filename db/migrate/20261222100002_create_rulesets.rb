class CreateRulesets < ActiveRecord::Migration[8.0]
  def change
    create_table :rulesets do |t|
      t.string :country, null: false # ISO 3166-1 alpha-2, e.g. "CZ"
      t.string :name, null: false
      t.string :currency, null: false
      t.string :default_locale, null: false, default: "en"
      t.jsonb :data, null: false, default: {} # VAT rates, deposit limits, indexation, deadlines...
      t.timestamps
    end
    add_index :rulesets, :country, unique: true
  end
end
