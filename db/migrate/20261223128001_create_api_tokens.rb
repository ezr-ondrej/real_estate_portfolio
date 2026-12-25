class CreateApiTokens < ActiveRecord::Migration[8.0]
  def change
    # Access tokens for AI agents (MCP). Only a SHA-256 digest is stored; the token is shown once.
    create_table :api_tokens do |t|
      t.string :name, null: false
      t.string :token_digest, null: false
      t.string :token_prefix, null: false # first characters, to recognise a token in the list
      t.string :role, null: false, default: "read" # read | draft
      t.references :created_by, foreign_key: { to_table: :users }
      t.date :expires_on
      t.datetime :last_used_at
      t.datetime :revoked_at
      t.timestamps
    end
    add_index :api_tokens, :token_digest, unique: true
    add_reference :audit_logs, :api_token, foreign_key: true
  end
end
