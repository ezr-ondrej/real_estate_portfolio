class CreateBankTransactions < ActiveRecord::Migration[8.0]
  def change
    create_table :bank_transactions do |t|
      t.string :bank_account, null: false, default: "main" # label of the account the money arrived on
      t.string :external_id, null: false # the bank's own id; makes imports idempotent
      t.date :booked_on, null: false
      t.decimal :amount, precision: 14, scale: 2, null: false # positive = money received
      t.string :currency, null: false, default: "CZK"
      t.string :counterparty_account
      t.string :counterparty_name
      t.string :variable_symbol
      t.string :message
      t.string :status, null: false, default: "unmatched" # unmatched | matched | ignored
      t.references :matched_lease, foreign_key: { to_table: :leases }
      t.jsonb :raw, null: false, default: {}
      t.timestamps
    end
    add_index :bank_transactions, %i[bank_account external_id], unique: true
  end
end
