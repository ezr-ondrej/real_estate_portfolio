class AddDriveLinkFlagsToDocuments < ActiveRecord::Migration[8.0]
  def change
    # linked_existing: file was already in Drive and only linked here (never delete it from Drive)
    add_column :documents, :linked_existing, :boolean, null: false, default: false
    # drive_export: Google Docs/Sheets/Slides file, downloaded as PDF via export
    add_column :documents, :drive_export, :boolean, null: false, default: false
  end
end
