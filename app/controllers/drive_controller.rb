require "google/apis/drive_v3"
require "googleauth"

# Browse the Google Drive root folder and link files that already exist there
# to properties, units, projects, invoices, etc. Linked files are never deleted from Drive.
class DriveController < ApplicationController
  before_action :require_writer # browsing shows everything under the Drive root
  before_action :require_drive
  rescue_from Google::Apis::Error, Signet::AuthorizationError, with: :drive_error

  ID_FORMAT = /\A[\w-]+\z/

  def index
    @drive = DriveStorage.new
    @attach = attach_target
    folder = params[:folder].presence
    return redirect_to(drive_path(attach: params[:attach].presence), alert: t("drive.invalid_folder")) if folder && !(folder.match?(ID_FORMAT) && @drive.within_root?(folder))

    @folder_id = folder || @drive.root_id
    @breadcrumb = folder ? @drive.breadcrumb(folder) : []
    @entries = @drive.list(@folder_id)
    @linked = Document.where(drive_file_id: @entries.map(&:id)).includes(:documentable).group_by(&:drive_file_id)
    @targets = link_targets
  end

  def link
    drive = DriveStorage.new
    file_id = params[:file_id].to_s
    type, id = params[:target].to_s.split(":")

    unless file_id.match?(ID_FORMAT) && Document::DOCUMENTABLE_TYPES.include?(type) && drive.within_root?(file_id)
      return redirect_back(fallback_location: drive_path, alert: t("drive.invalid_file"), status: :see_other)
    end

    meta = drive.metadata(file_id)
    native = DriveStorage.google_native?(meta.mime_type)
    document = Document.new(
      documentable_type: type, documentable_id: id,
      title: params[:title].presence || meta.name, doc_type: params[:doc_type],
      drive_file_id: file_id, linked_existing: true, drive_export: native,
      filename: native ? "#{meta.name}.pdf" : meta.name,
      content_type: native ? "application/pdf" : meta.mime_type,
      byte_size: meta.size, uploaded_by: current_user
    )

    if document.save
      redirect_to polymorphic_path(document.home), notice: t("drive.linked"), status: :see_other
    else
      redirect_back fallback_location: drive_path, alert: document.errors.full_messages.to_sentence, status: :see_other
    end
  end

  private

  # The record a file is being attached to ("Property:3"), when the browser was opened from a record's documents.
  def attach_target
    type, id = params[:attach].to_s.split(":")
    return nil unless Document::DOCUMENTABLE_TYPES.include?(type) && id.to_s.match?(/\A\d+\z/)

    type.constantize.find_by(id: id)
  end

  def require_drive
    redirect_to root_path, alert: t("drive.not_configured") unless DriveStorage.configured?
  end

  def drive_error(error)
    Rails.logger.error("Drive error: #{error.class}: #{error.message}")
    redirect_to root_path, alert: t("drive.error")
  end

  # [[group label, [[option label, "Type:id"], ...]], ...] for the "attach to" menu.
  def link_targets
    {
      Property => Property.order(:name), Unit => Unit.includes(:property).order(:name),
      Project => Project.order(:name), Invoice => Invoice.includes(:contractor).order(created_at: :desc),
      Quote => Quote.includes(:contractor).order(created_at: :desc),
      Expense => Expense.order(incurred_on: :desc),
      Loan => Loan.order(:name),
      UtilityContract => UtilityContract.includes(:supplier, :property).order(:service_type),
      Owner => Owner.order(:name), Party => Party.order(:name)
    }.map do |model, records|
      [ model.model_name.human, records.map { |r| [ r.to_s, "#{model.name}:#{r.id}" ] } ]
    end.reject { |_, options| options.empty? }
  end
end
