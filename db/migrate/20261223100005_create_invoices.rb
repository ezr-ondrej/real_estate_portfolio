class CreateInvoices < ActiveRecord::Migration[8.0]
  def change
    create_table :invoices do |t|
      t.references :project, null: false, foreign_key: true
      t.references :budget_line, foreign_key: true
      t.references :contractor, null: false, foreign_key: { to_table: :parties }
      t.string :invoice_number, null: false
      t.date :issue_date
      t.date :due_date
      t.decimal :amount, precision: 14, scale: 2, null: false # gross, incl. VAT
      t.decimal :vat_rate, precision: 5, scale: 2
      t.decimal :vat_amount, precision: 14, scale: 2
      t.decimal :retention_amount, precision: 14, scale: 2, null: false, default: 0 # holdback not yet payable
      t.text :notes
      t.timestamps
    end
    add_index :invoices, %i[contractor_id invoice_number], unique: true
  end
end
