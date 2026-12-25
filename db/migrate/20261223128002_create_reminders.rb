class CreateReminders < ActiveRecord::Migration[8.0]
  def change
    create_table :reminders do |t|
      t.string :title, null: false
      t.text :body
      t.date :due_on
      t.string :status, null: false, default: "open" # open | done
      t.date :completed_on
      t.references :property, foreign_key: true
      t.string :subject_type # optional link to a lease, project, contract, ...
      t.bigint :subject_id
      t.string :source, null: false, default: "user" # user | agent
      t.references :api_token, foreign_key: true
      t.timestamps
    end
    add_index :reminders, %i[status due_on]
  end
end
