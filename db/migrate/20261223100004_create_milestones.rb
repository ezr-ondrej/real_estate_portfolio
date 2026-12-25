class CreateMilestones < ActiveRecord::Migration[8.0]
  def change
    create_table :milestones do |t|
      t.references :project, null: false, foreign_key: true
      t.string :name, null: false
      t.date :planned_start
      t.date :planned_end
      t.date :actual_end
      t.string :status, null: false, default: "pending"
      t.references :depends_on, foreign_key: { to_table: :milestones }
      t.text :notes
      t.timestamps
    end
  end
end
