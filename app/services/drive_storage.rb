require "google/apis/drive_v3"
require "googleauth"

# Thin wrapper around the Google Drive API using the OAuth refresh token of the
# single Drive account that owns all documents. Users never need Drive access:
# the app uploads and proxies downloads on their behalf.
class DriveStorage
  FOLDER_MIME = "application/vnd.google-apps.folder".freeze
  REQUIRED_ENV = %w[GOOGLE_CLIENT_ID GOOGLE_CLIENT_SECRET GOOGLE_REFRESH_TOKEN GOOGLE_DRIVE_ROOT_FOLDER_ID].freeze

  class NotConfigured < StandardError; end

  def self.configured?
    REQUIRED_ENV.all? { |key| ENV[key].present? }
  end

  def initialize
    raise NotConfigured, "Google Drive environment variables are missing" unless self.class.configured?

    credentials = Google::Auth::UserRefreshCredentials.new(
      client_id: ENV.fetch("GOOGLE_CLIENT_ID"),
      client_secret: ENV.fetch("GOOGLE_CLIENT_SECRET"),
      refresh_token: ENV.fetch("GOOGLE_REFRESH_TOKEN"),
      scope: [ "https://www.googleapis.com/auth/drive" ]
    )
    credentials.fetch_access_token!

    @drive = Google::Apis::DriveV3::DriveService.new
    @drive.authorization = credentials
  end

  # Uploads an IO into the (auto-created) folder path and returns the Drive file id.
  def upload(io, filename:, content_type:, folder_path:)
    folder_id = ensure_folder(folder_path)
    metadata = Google::Apis::DriveV3::File.new(name: filename, parents: [ folder_id ])
    @drive.create_file(metadata, upload_source: io, content_type: content_type, fields: "id").id
  end

  def download(file_id, export_pdf: false)
    io = StringIO.new
    if export_pdf
      @drive.export_file(file_id, "application/pdf", download_dest: io)
    else
      @drive.get_file(file_id, download_dest: io)
    end
    io.string
  end

  def root_id = ENV.fetch("GOOGLE_DRIVE_ROOT_FOLDER_ID")

  # Folders first, then files, for one folder (defaults to the root folder).
  def list(folder_id = root_id)
    files = []
    token = nil
    5.times do
      result = @drive.list_files(
        q: "'#{folder_id}' in parents and trashed=false",
        fields: "nextPageToken, files(id,name,mimeType,size,modifiedTime)",
        order_by: "folder,name", page_size: 200, page_token: token
      )
      files.concat(result.files || [])
      token = result.next_page_token
      break unless token
    end
    files
  end

  def metadata(file_id)
    @drive.get_file(file_id, fields: "id,name,mimeType,size,parents")
  end

  # True only if file_id is the root folder or lives somewhere below it.
  def within_root?(file_id)
    current = file_id
    12.times do
      return true if current == root_id

      parent = metadata(current).parents&.first
      return false unless parent

      current = parent
    end
    false
  end

  # [[id, name], ...] from the root folder down to folder_id (root excluded).
  def breadcrumb(folder_id)
    trail = []
    current = folder_id
    12.times do
      break if current == root_id

      meta = metadata(current)
      trail.unshift([ meta.id, meta.name ])
      current = meta.parents&.first
      break unless current
    end
    trail
  end

  def self.folder?(mime_type) = mime_type == FOLDER_MIME
  def self.google_native?(mime_type) = mime_type.to_s.start_with?("application/vnd.google-apps.") && !folder?(mime_type)

  def delete(file_id)
    @drive.delete_file(file_id)
  end

  private

  def ensure_folder(path)
    path.inject(ENV.fetch("GOOGLE_DRIVE_ROOT_FOLDER_ID")) do |parent_id, name|
      find_or_create_folder(name, parent_id)
    end
  end

  def find_or_create_folder(name, parent_id)
    escaped = name.gsub("\\") { "\\\\" }.gsub("'") { "\\'" }
    query = "mimeType='#{FOLDER_MIME}' and name='#{escaped}' and '#{parent_id}' in parents and trashed=false"
    existing = @drive.list_files(q: query, fields: "files(id)", page_size: 1).files&.first
    return existing.id if existing

    folder = Google::Apis::DriveV3::File.new(name: name, mime_type: FOLDER_MIME, parents: [ parent_id ])
    @drive.create_file(folder, fields: "id").id
  end
end
