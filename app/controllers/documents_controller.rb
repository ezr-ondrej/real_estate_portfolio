class DocumentsController < ApplicationController
  INLINE_TYPES = %w[application/pdf image/png image/jpeg image/gif image/webp].freeze

  def index
    @documents = Document.includes(:documentable, :uploaded_by).order(created_at: :desc)
  end

  # Files are proxied through the app so users never need Google Drive access.
  def show
    document = Document.find(params[:id])
    # Only PDFs and common images open in the browser. Anything else (HTML, SVG, ...)
    # is forced to download so an uploaded file can never run scripts on this site.
    inline = INLINE_TYPES.include?(document.content_type)
    send_data document.read_file,
              filename: document.filename || document.title,
              type: inline ? document.content_type : "application/octet-stream",
              disposition: inline ? "inline" : "attachment"
  rescue StandardError => e
    Rails.logger.error("Document download failed (#{params[:id]}): #{e.message}")
    redirect_back fallback_location: documents_path, alert: t("flash.download_failed")
  end

  def create
    @document = Document.new(document_params.merge(uploaded_by: current_user))
    @document.documentable_type, @document.documentable_id = params[:target].split(":") if params[:target].to_s.include?(":") && Document::DOCUMENTABLE_TYPES.include?(params[:target].split(":").first)
    upload = params.dig(:document, :file)

    if upload.blank?
      @document.errors.add(:file, :blank)
    elsif upload.size > Document::MAX_SIZE
      @document.errors.add(:file, :too_big)
    elsif @document.valid?
      begin
        @document.store!(upload)
        @document.save!
        return redirect_to polymorphic_path(@document.home), notice: t("flash.created"), status: :see_other
      rescue StandardError => e
        Rails.logger.error("Document upload failed: #{e.class}: #{e.message}")
        @document.errors.add(:base, t("flash.upload_failed"))
      end
    end

    redirect_back fallback_location: documents_path,
                  alert: @document.errors.full_messages.to_sentence, status: :see_other
  end

  def destroy
    document = Document.find(params[:id])
    parent = document.home
    document.delete_stored_file
    document.destroy
    redirect_to polymorphic_path(parent), notice: t("flash.deleted"), status: :see_other
  end

  private

  def document_params
    attrs = params.require(:document).permit(:title, :doc_type, :documentable_type, :documentable_id)
    # Never resolve an arbitrary class name coming from the browser.
    attrs[:documentable_type] = nil unless Document::DOCUMENTABLE_TYPES.include?(attrs[:documentable_type])
    attrs
  end
end
