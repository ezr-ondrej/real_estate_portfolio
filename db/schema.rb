# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_23_128002) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "api_tokens", force: :cascade do |t|
    t.string "name", null: false
    t.string "token_digest", null: false
    t.string "token_prefix", null: false
    t.string "role", default: "read", null: false
    t.bigint "created_by_id"
    t.date "expires_on"
    t.datetime "last_used_at"
    t.datetime "revoked_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_api_tokens_on_created_by_id"
    t.index ["token_digest"], name: "index_api_tokens_on_token_digest", unique: true
  end

  create_table "audit_logs", force: :cascade do |t|
    t.bigint "user_id"
    t.string "auditable_type", null: false
    t.bigint "auditable_id", null: false
    t.string "action", null: false
    t.jsonb "data", default: {}, null: false
    t.datetime "created_at", null: false
    t.bigint "api_token_id"
    t.index ["api_token_id"], name: "index_audit_logs_on_api_token_id"
    t.index ["auditable_type", "auditable_id"], name: "index_audit_logs_on_auditable_type_and_auditable_id"
    t.index ["user_id"], name: "index_audit_logs_on_user_id"
  end

  create_table "bank_transactions", force: :cascade do |t|
    t.string "bank_account", default: "main", null: false
    t.string "external_id", null: false
    t.date "booked_on", null: false
    t.decimal "amount", precision: 14, scale: 2, null: false
    t.string "currency", default: "CZK", null: false
    t.string "counterparty_account"
    t.string "counterparty_name"
    t.string "variable_symbol"
    t.string "message"
    t.string "status", default: "unmatched", null: false
    t.bigint "matched_lease_id"
    t.jsonb "raw", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "manual_pairing", default: false, null: false
    t.index ["bank_account", "external_id"], name: "index_bank_transactions_on_bank_account_and_external_id", unique: true
    t.index ["matched_lease_id"], name: "index_bank_transactions_on_matched_lease_id"
  end

  create_table "budget_lines", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.string "category", default: "other", null: false
    t.string "description"
    t.decimal "planned_amount", precision: 14, scale: 2, default: "0.0", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["project_id"], name: "index_budget_lines_on_project_id"
  end

  create_table "documents", force: :cascade do |t|
    t.string "documentable_type", null: false
    t.bigint "documentable_id", null: false
    t.string "title", null: false
    t.string "doc_type", default: "other", null: false
    t.string "filename"
    t.string "content_type"
    t.bigint "byte_size"
    t.string "drive_file_id"
    t.bigint "uploaded_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "linked_existing", default: false, null: false
    t.boolean "drive_export", default: false, null: false
    t.index ["documentable_type", "documentable_id"], name: "index_documents_on_documentable"
    t.index ["drive_file_id"], name: "index_documents_on_drive_file_id"
    t.index ["uploaded_by_id"], name: "index_documents_on_uploaded_by_id"
  end

  create_table "expenses", force: :cascade do |t|
    t.bigint "property_id", null: false
    t.bigint "unit_id"
    t.bigint "payee_id"
    t.string "category", default: "other", null: false
    t.date "incurred_on", null: false
    t.decimal "amount", precision: 14, scale: 2, null: false
    t.decimal "vat_rate", precision: 5, scale: 2
    t.decimal "vat_amount", precision: 14, scale: 2
    t.string "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["payee_id"], name: "index_expenses_on_payee_id"
    t.index ["property_id", "incurred_on"], name: "index_expenses_on_property_id_and_incurred_on"
    t.index ["property_id"], name: "index_expenses_on_property_id"
    t.index ["unit_id"], name: "index_expenses_on_unit_id"
  end

  create_table "incomes", force: :cascade do |t|
    t.bigint "property_id", null: false
    t.bigint "unit_id"
    t.bigint "tenant_id"
    t.string "category", default: "rent", null: false
    t.date "received_on", null: false
    t.decimal "amount", precision: 14, scale: 2, null: false
    t.string "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["property_id", "received_on"], name: "index_incomes_on_property_id_and_received_on"
    t.index ["property_id"], name: "index_incomes_on_property_id"
    t.index ["tenant_id"], name: "index_incomes_on_tenant_id"
    t.index ["unit_id"], name: "index_incomes_on_unit_id"
  end

  create_table "invoices", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.bigint "budget_line_id"
    t.bigint "contractor_id", null: false
    t.string "invoice_number", null: false
    t.date "issue_date"
    t.date "due_date"
    t.decimal "amount", precision: 14, scale: 2, null: false
    t.decimal "vat_rate", precision: 5, scale: 2
    t.decimal "vat_amount", precision: 14, scale: 2
    t.decimal "retention_amount", precision: 14, scale: 2, default: "0.0", null: false
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["budget_line_id"], name: "index_invoices_on_budget_line_id"
    t.index ["contractor_id", "invoice_number"], name: "index_invoices_on_contractor_id_and_invoice_number", unique: true
    t.index ["contractor_id"], name: "index_invoices_on_contractor_id"
    t.index ["project_id"], name: "index_invoices_on_project_id"
  end

  create_table "lease_advances", force: :cascade do |t|
    t.bigint "lease_id", null: false
    t.string "service_type", null: false
    t.date "effective_on", null: false
    t.decimal "monthly_amount", precision: 14, scale: 2, null: false
    t.string "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["lease_id", "service_type", "effective_on"], name: "index_lease_advances_on_lease_type_and_date", unique: true
    t.index ["lease_id"], name: "index_lease_advances_on_lease_id"
  end

  create_table "leases", force: :cascade do |t|
    t.bigint "property_id", null: false
    t.bigint "unit_id"
    t.bigint "tenant_id", null: false
    t.date "start_date", null: false
    t.date "end_date"
    t.decimal "monthly_rent", precision: 14, scale: 2, null: false
    t.decimal "service_charges", precision: 14, scale: 2, default: "0.0", null: false
    t.integer "due_day", default: 1, null: false
    t.string "variable_symbol"
    t.string "tenant_account"
    t.decimal "deposit_amount", precision: 14, scale: 2, default: "0.0", null: false
    t.date "deposit_received_on"
    t.integer "notice_months", default: 3, null: false
    t.string "indexation_type", default: "none", null: false
    t.decimal "indexation_percent", precision: 5, scale: 2
    t.integer "indexation_month"
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "occupants", default: 1, null: false
    t.index ["property_id"], name: "index_leases_on_property_id"
    t.index ["tenant_id"], name: "index_leases_on_tenant_id"
    t.index ["unit_id"], name: "index_leases_on_unit_id"
    t.index ["variable_symbol"], name: "index_leases_on_variable_symbol", unique: true
  end

  create_table "loan_terms", force: :cascade do |t|
    t.bigint "loan_id", null: false
    t.date "effective_on", null: false
    t.decimal "interest_rate", precision: 6, scale: 3, null: false
    t.decimal "monthly_payment", precision: 14, scale: 2, null: false
    t.string "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["loan_id", "effective_on"], name: "index_loan_terms_on_loan_id_and_effective_on", unique: true
    t.index ["loan_id"], name: "index_loan_terms_on_loan_id"
  end

  create_table "loans", force: :cascade do |t|
    t.bigint "property_id", null: false
    t.bigint "lender_id"
    t.string "kind", default: "mortgage", null: false
    t.string "name", null: false
    t.string "loan_number"
    t.decimal "principal", precision: 14, scale: 2, null: false
    t.date "start_date", null: false
    t.date "end_date"
    t.decimal "interest_rate", precision: 6, scale: 3, null: false
    t.decimal "monthly_payment", precision: 14, scale: 2, null: false
    t.integer "payment_day", default: 1, null: false
    t.date "fixation_until"
    t.decimal "balance_confirmed", precision: 14, scale: 2
    t.date "balance_confirmed_on"
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["lender_id"], name: "index_loans_on_lender_id"
    t.index ["property_id"], name: "index_loans_on_property_id"
  end

  create_table "milestones", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.string "name", null: false
    t.date "planned_start"
    t.date "planned_end"
    t.date "actual_end"
    t.string "status", default: "pending", null: false
    t.bigint "depends_on_id"
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["depends_on_id"], name: "index_milestones_on_depends_on_id"
    t.index ["project_id"], name: "index_milestones_on_project_id"
  end

  create_table "owners", force: :cascade do |t|
    t.string "kind", default: "individual", null: false
    t.string "name", null: false
    t.string "tax_id"
    t.string "country", default: "CZ", null: false
    t.boolean "vat_recoverable", default: false, null: false
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "ownerships", force: :cascade do |t|
    t.bigint "owner_id", null: false
    t.bigint "property_id", null: false
    t.decimal "share_percent", precision: 5, scale: 2, default: "100.0", null: false
    t.date "valid_from"
    t.date "valid_to"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["owner_id"], name: "index_ownerships_on_owner_id"
    t.index ["property_id"], name: "index_ownerships_on_property_id"
  end

  create_table "parties", force: :cascade do |t|
    t.string "kind", default: "person", null: false
    t.string "name", null: false
    t.string "roles", default: [], null: false, array: true
    t.string "email"
    t.string "phone"
    t.string "address"
    t.string "tax_id"
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["roles"], name: "index_parties_on_roles", using: :gin
  end

  create_table "payments", force: :cascade do |t|
    t.bigint "invoice_id", null: false
    t.date "paid_on", null: false
    t.decimal "amount", precision: 14, scale: 2, null: false
    t.string "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["invoice_id"], name: "index_payments_on_invoice_id"
  end

  create_table "projects", force: :cascade do |t|
    t.bigint "property_id", null: false
    t.bigint "unit_id"
    t.string "name", null: false
    t.string "status", default: "planned", null: false
    t.text "scope"
    t.date "start_date"
    t.date "target_end_date"
    t.date "actual_end_date"
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["property_id"], name: "index_projects_on_property_id"
    t.index ["unit_id"], name: "index_projects_on_unit_id"
  end

  create_table "properties", force: :cascade do |t|
    t.string "name", null: false
    t.string "property_type", default: "apartment", null: false
    t.string "address_line"
    t.string "postal_code"
    t.string "city"
    t.string "country", default: "CZ", null: false
    t.string "currency", null: false
    t.date "purchase_date"
    t.decimal "purchase_price", precision: 14, scale: 2
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "property_valuations", force: :cascade do |t|
    t.bigint "property_id", null: false
    t.date "valued_on", null: false
    t.decimal "value", precision: 14, scale: 2, null: false
    t.string "source", default: "own_estimate", null: false
    t.string "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["property_id", "valued_on"], name: "index_property_valuations_on_property_id_and_valued_on"
    t.index ["property_id"], name: "index_property_valuations_on_property_id"
  end

  create_table "quotes", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.bigint "budget_line_id"
    t.bigint "contractor_id", null: false
    t.string "description"
    t.decimal "amount", precision: 14, scale: 2, null: false
    t.decimal "vat_rate", precision: 5, scale: 2
    t.decimal "vat_amount", precision: 14, scale: 2
    t.date "received_on"
    t.date "valid_until"
    t.string "status", default: "requested", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["budget_line_id"], name: "index_quotes_on_budget_line_id"
    t.index ["contractor_id"], name: "index_quotes_on_contractor_id"
    t.index ["project_id"], name: "index_quotes_on_project_id"
  end

  create_table "reminders", force: :cascade do |t|
    t.string "title", null: false
    t.text "body"
    t.date "due_on"
    t.string "status", default: "open", null: false
    t.date "completed_on"
    t.bigint "property_id"
    t.string "subject_type"
    t.bigint "subject_id"
    t.string "source", default: "user", null: false
    t.bigint "api_token_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["api_token_id"], name: "index_reminders_on_api_token_id"
    t.index ["property_id"], name: "index_reminders_on_property_id"
    t.index ["status", "due_on"], name: "index_reminders_on_status_and_due_on"
  end

  create_table "rent_adjustments", force: :cascade do |t|
    t.bigint "lease_id", null: false
    t.date "effective_on", null: false
    t.decimal "monthly_rent", precision: 14, scale: 2, null: false
    t.string "reason", default: "agreement", null: false
    t.string "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["lease_id", "effective_on"], name: "index_rent_adjustments_on_lease_id_and_effective_on", unique: true
    t.index ["lease_id"], name: "index_rent_adjustments_on_lease_id"
  end

  create_table "rent_charges", force: :cascade do |t|
    t.bigint "lease_id", null: false
    t.date "period_on", null: false
    t.date "due_on", null: false
    t.decimal "rent_amount", precision: 14, scale: 2, null: false
    t.decimal "service_amount", precision: 14, scale: 2, default: "0.0", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["lease_id", "period_on"], name: "index_rent_charges_on_lease_id_and_period_on", unique: true
    t.index ["lease_id"], name: "index_rent_charges_on_lease_id"
  end

  create_table "rent_payments", force: :cascade do |t|
    t.bigint "rent_charge_id", null: false
    t.bigint "bank_transaction_id"
    t.date "paid_on", null: false
    t.decimal "amount", precision: 14, scale: 2, null: false
    t.string "source", default: "manual", null: false
    t.string "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["bank_transaction_id"], name: "index_rent_payments_on_bank_transaction_id"
    t.index ["rent_charge_id"], name: "index_rent_payments_on_rent_charge_id"
  end

  create_table "roi_assumptions", force: :cascade do |t|
    t.bigint "property_id", null: false
    t.decimal "expected_monthly_rent", precision: 14, scale: 2
    t.decimal "occupancy_pct", precision: 5, scale: 2, default: "100.0", null: false
    t.decimal "expected_annual_expenses", precision: 14, scale: 2
    t.decimal "rent_growth_pct", precision: 5, scale: 2, default: "0.0", null: false
    t.decimal "expense_growth_pct", precision: 5, scale: 2, default: "0.0", null: false
    t.decimal "appreciation_pct", precision: 5, scale: 2, default: "0.0", null: false
    t.decimal "selling_cost_pct", precision: 5, scale: 2, default: "0.0", null: false
    t.integer "horizon_years", default: 10, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["property_id"], name: "index_roi_assumptions_on_property_id", unique: true
  end

  create_table "rulesets", force: :cascade do |t|
    t.string "country", null: false
    t.string "name", null: false
    t.string "currency", null: false
    t.string "default_locale", default: "en", null: false
    t.jsonb "data", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["country"], name: "index_rulesets_on_country", unique: true
  end

  create_table "service_settlement_lines", force: :cascade do |t|
    t.bigint "service_settlement_id", null: false
    t.string "service_type", null: false
    t.decimal "cost", precision: 14, scale: 2, default: "0.0", null: false
    t.decimal "advances_charged", precision: 14, scale: 2, default: "0.0", null: false
    t.decimal "advances_paid", precision: 14, scale: 2, default: "0.0", null: false
    t.boolean "estimated", default: false, null: false
    t.string "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["service_settlement_id"], name: "index_service_settlement_lines_on_service_settlement_id"
  end

  create_table "service_settlements", force: :cascade do |t|
    t.bigint "lease_id", null: false
    t.date "period_start", null: false
    t.date "period_end", null: false
    t.string "status", default: "draft", null: false
    t.date "issued_on"
    t.date "settled_on"
    t.jsonb "details", default: [], null: false
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["lease_id"], name: "index_service_settlements_on_lease_id"
  end

  create_table "units", force: :cascade do |t|
    t.bigint "property_id", null: false
    t.string "name", null: false
    t.decimal "area_m2", precision: 8, scale: 2
    t.integer "rooms"
    t.string "status", default: "vacant", null: false
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["property_id", "name"], name: "index_units_on_property_id_and_name", unique: true
    t.index ["property_id"], name: "index_units_on_property_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email", null: false
    t.string "password_digest", null: false
    t.string "name", null: false
    t.string "role", default: "accountant", null: false
    t.string "locale", default: "en", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_users_on_email", unique: true
  end

  create_table "utility_advance_changes", force: :cascade do |t|
    t.bigint "utility_contract_id", null: false
    t.date "effective_on", null: false
    t.decimal "monthly_amount", precision: 14, scale: 2, null: false
    t.string "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["utility_contract_id", "effective_on"], name: "index_utility_advance_changes_on_contract_and_date", unique: true
    t.index ["utility_contract_id"], name: "index_utility_advance_changes_on_utility_contract_id"
  end

  create_table "utility_arrangements", force: :cascade do |t|
    t.bigint "property_id", null: false
    t.bigint "unit_id"
    t.string "service_type", null: false
    t.string "handled_by", default: "tenant", null: false
    t.text "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["property_id", "unit_id", "service_type"], name: "index_utility_arrangements_unique", unique: true
    t.index ["property_id"], name: "index_utility_arrangements_on_property_id"
    t.index ["unit_id"], name: "index_utility_arrangements_on_unit_id"
  end

  create_table "utility_bills", force: :cascade do |t|
    t.bigint "utility_contract_id", null: false
    t.date "period_start", null: false
    t.date "period_end", null: false
    t.decimal "amount", precision: 14, scale: 2, null: false
    t.decimal "vat_rate", precision: 5, scale: 2
    t.decimal "vat_amount", precision: 14, scale: 2
    t.decimal "advances_paid", precision: 14, scale: 2, null: false
    t.decimal "consumption", precision: 14, scale: 3
    t.string "consumption_unit"
    t.string "invoice_number"
    t.date "issued_on"
    t.date "due_on"
    t.date "settled_on"
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["utility_contract_id"], name: "index_utility_bills_on_utility_contract_id"
  end

  create_table "utility_consumptions", force: :cascade do |t|
    t.bigint "utility_bill_id", null: false
    t.bigint "unit_id", null: false
    t.decimal "quantity", precision: 14, scale: 3, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["unit_id"], name: "index_utility_consumptions_on_unit_id"
    t.index ["utility_bill_id", "unit_id"], name: "index_utility_consumptions_on_bill_and_unit", unique: true
    t.index ["utility_bill_id"], name: "index_utility_consumptions_on_utility_bill_id"
  end

  create_table "utility_contracts", force: :cascade do |t|
    t.bigint "property_id", null: false
    t.bigint "unit_id"
    t.bigint "supplier_id", null: false
    t.string "service_type", default: "electricity", null: false
    t.string "contract_number"
    t.date "start_date", null: false
    t.date "end_date"
    t.decimal "monthly_advance", precision: 14, scale: 2, default: "0.0", null: false
    t.integer "billing_month"
    t.boolean "rechargeable", default: true, null: false
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "allocation_method", default: "area", null: false
    t.index ["property_id"], name: "index_utility_contracts_on_property_id"
    t.index ["supplier_id"], name: "index_utility_contracts_on_supplier_id"
    t.index ["unit_id"], name: "index_utility_contracts_on_unit_id"
  end

  create_table "utility_shares", force: :cascade do |t|
    t.bigint "utility_contract_id", null: false
    t.bigint "unit_id", null: false
    t.decimal "share_percent", precision: 5, scale: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["unit_id"], name: "index_utility_shares_on_unit_id"
    t.index ["utility_contract_id", "unit_id"], name: "index_utility_shares_on_contract_and_unit", unique: true
    t.index ["utility_contract_id"], name: "index_utility_shares_on_utility_contract_id"
  end

  create_table "warranties", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.bigint "contractor_id"
    t.string "item", null: false
    t.date "expires_on", null: false
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["contractor_id"], name: "index_warranties_on_contractor_id"
    t.index ["project_id"], name: "index_warranties_on_project_id"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "api_tokens", "users", column: "created_by_id"
  add_foreign_key "audit_logs", "api_tokens"
  add_foreign_key "audit_logs", "users"
  add_foreign_key "bank_transactions", "leases", column: "matched_lease_id"
  add_foreign_key "budget_lines", "projects"
  add_foreign_key "documents", "users", column: "uploaded_by_id"
  add_foreign_key "expenses", "parties", column: "payee_id"
  add_foreign_key "expenses", "properties"
  add_foreign_key "expenses", "units"
  add_foreign_key "incomes", "parties", column: "tenant_id"
  add_foreign_key "incomes", "properties"
  add_foreign_key "incomes", "units"
  add_foreign_key "invoices", "budget_lines"
  add_foreign_key "invoices", "parties", column: "contractor_id"
  add_foreign_key "invoices", "projects"
  add_foreign_key "lease_advances", "leases"
  add_foreign_key "leases", "parties", column: "tenant_id"
  add_foreign_key "leases", "properties"
  add_foreign_key "leases", "units"
  add_foreign_key "loan_terms", "loans"
  add_foreign_key "loans", "parties", column: "lender_id"
  add_foreign_key "loans", "properties"
  add_foreign_key "milestones", "milestones", column: "depends_on_id"
  add_foreign_key "milestones", "projects"
  add_foreign_key "ownerships", "owners"
  add_foreign_key "ownerships", "properties"
  add_foreign_key "payments", "invoices"
  add_foreign_key "projects", "properties"
  add_foreign_key "projects", "units"
  add_foreign_key "property_valuations", "properties"
  add_foreign_key "quotes", "budget_lines"
  add_foreign_key "quotes", "parties", column: "contractor_id"
  add_foreign_key "quotes", "projects"
  add_foreign_key "reminders", "api_tokens"
  add_foreign_key "reminders", "properties"
  add_foreign_key "rent_adjustments", "leases"
  add_foreign_key "rent_charges", "leases"
  add_foreign_key "rent_payments", "bank_transactions"
  add_foreign_key "rent_payments", "rent_charges"
  add_foreign_key "roi_assumptions", "properties"
  add_foreign_key "service_settlement_lines", "service_settlements"
  add_foreign_key "service_settlements", "leases"
  add_foreign_key "units", "properties"
  add_foreign_key "utility_advance_changes", "utility_contracts"
  add_foreign_key "utility_arrangements", "properties"
  add_foreign_key "utility_arrangements", "units"
  add_foreign_key "utility_bills", "utility_contracts"
  add_foreign_key "utility_consumptions", "units"
  add_foreign_key "utility_consumptions", "utility_bills"
  add_foreign_key "utility_contracts", "parties", column: "supplier_id"
  add_foreign_key "utility_contracts", "properties"
  add_foreign_key "utility_contracts", "units"
  add_foreign_key "utility_shares", "units"
  add_foreign_key "utility_shares", "utility_contracts"
  add_foreign_key "warranties", "parties", column: "contractor_id"
  add_foreign_key "warranties", "projects"
end
