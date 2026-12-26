# Metadata for a file attached to a Property, Unit, Party or Owner.
# The file itself lives in Google Drive (drive_file_id) when Drive is configured,
# otherwise in Active Storage on local disk (development fallback).
class Document < ApplicationRecord
  include Auditable

  TYPES = %w[contract permit plan photo invoice inspection insurance other].freeze
  ENUMS = { doc_type: TYPES }.freeze
  DOCUMENTABLE_TYPES = %w[Property Unit Party Owner Project Quote Invoice Expense Lease UtilityContract UtilityBill Loan].freeze
  MAX_SIZE = 50.megabytes

  belongs_to :documentable, polymorphic: true
  belongs_to :uploaded_by, class_name: "User", optional: true
  has_one_attached :file

  validates :title, presence: true
  validates :doc_type, inclusion: { in: TYPES }
  validates :documentable_type, inclusion: { in: DOCUMENTABLE_TYPES }

  # Page that shows this document: units have no page of their own, their property does.
  def home = documentable.is_a?(Unit) ? documentable.property : documentable

  def in_drive? = drive_file_id.present?

  # Folder names below the Drive root, e.g. ["Properties", "Main St 5"].
  def folder_path
    case documentable
    when Property then [ "Properties", documentable.name ]
    when Unit then [ "Properties", documentable.property.name, "Units", documentable.name ]
    when Party then [ "Parties", documentable.name ]
    when Owner then [ "Owners", documentable.name ]
    when Project then project_folder(documentable)
    when Quote then project_folder(documentable.project) + [ "Quotes" ]
    when Invoice then project_folder(documentable.project) + [ "Invoices" ]
    when Lease then [ "Properties", documentable.property.name, "Leases", documentable.tenant.name ]
    when UtilityContract then utility_folder(documentable)
    when UtilityBill then utility_folder(documentable.utility_contract) + [ "Bills" ]
    when Loan then [ "Properties", documentable.property.name, "Loans", documentable.name ]
    when Expense then [ "Properties", documentable.property.name, "Expenses" ]
    else [ "Other" ]
    end
  end

  def project_folder(project) = [ "Projects", project.property.name, project.name ]
  def utility_folder(contract) = [ "Properties", contract.property.name, "Utilities", "#{contract.label} - #{contract.supplier.name}" ]
  private :project_folder, :utility_folder

  # Stores the uploaded file (Drive if configured, else local disk) and fills metadata.
  def store!(upload)
    self.filename = upload.original_filename
    self.content_type = upload.content_type
    self.byte_size = upload.size

    if DriveStorage.configured?
      self.drive_file_id = DriveStorage.new.upload(
        upload.tempfile, filename: filename, content_type: content_type, folder_path: folder_path
      )
    else
      file.attach(upload)
    end
  end

  def read_file
    in_drive? ? DriveStorage.new.download(drive_file_id, export_pdf: drive_export) : file.download
  end

  def delete_stored_file
    DriveStorage.new.delete(drive_file_id) if in_drive? && !linked_existing
  rescue StandardError => e
    Rails.logger.error("Drive delete failed for document #{id}: #{e.message}")
  end

  def to_s = title
end
