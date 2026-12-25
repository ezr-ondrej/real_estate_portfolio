class CreateDocuments < ActiveRecord::Migration[8.0]
  def change
    create_table :documents do |t|
      t.references :documentable, polymorphic: true, null: false
      t.string :title, null: false
      t.string :doc_type, null: false, default: "other"
      t.string :filename
      t.string :content_type
      t.bigint :byte_size
      t.string :drive_file_id # set when stored in Google Drive; otherwise file is in Active Storage
      t.references :uploaded_by, foreign_key: { to_table: :users }
      t.timestamps
    end
    add_index :documents, :drive_file_id
  end
end
