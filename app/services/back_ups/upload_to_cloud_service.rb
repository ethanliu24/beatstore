# frozen_string_literal: true

require "google/apis/drive_v3"
require "googleauth"
require "singleton"
require "stringio"

module BackUps
  class UploadToCloudService
    include Singleton

    API_SCOPE = "https://www.googleapis.com/auth/drive.file"
    RETURNED_FILE_METADATA = "id, name, size, parents, webViewLink, md5Checksum"
    FOLDER_IDS = {
      primary: Settings.backup.google_drive.folders.primary,
      queue: Settings.backup.google_drive.folders.queue,
      cable: Settings.backup.google_drive.folders.cable,
      cache: Settings.backup.google_drive.folders.cache,
      errors: Settings.backup.google_drive.folders.errors
    }.freeze

    def initialize
      @google_drive = build_google_drive
    end

    def call(backup, db_key:)
      db_key = db_key.to_sym

      if backup.class.name != "BackUps::DumpDatabaseService::Result"
        raise ArgumentError, "<backup> must be a BackUps::DumpDatabaseService::Result, but got #{backup.class.name}"
      end

      unless backup.ok?
        raise ArgumentError, "Cannot upload a failed dump: #{backup.failure_message}"
      end

      unless FOLDER_IDS.keys.include?(db_key)
        raise ArgumentError, "No Google Drive backup folder is configured for database key #{db_key.inspect}. Supported keys are #{FOLDER_IDS.keys.join(', ')}."
      end

      file = create_file(
        db_key:,
        filename: backup.filename,
        file_path: backup.path,
        content_type: backup.content_type
      )

      Metric.track(Metrics::Name::BACKUP_GOOGLE_DRIVE_UPLOAD_RESULT, tags: {
        status: :success,
        file_id: file.id,
        file_name: file.name,
        file_size: file.size,
        file_parents: file.parents,
        file_web_view_link: file.web_view_link,
        file_md5_checksum: file.md5_checksum
      })

      file
    rescue => e
      Metric.track(Metrics::Name::BACKUP_GOOGLE_DRIVE_UPLOAD_RESULT, tags: { status: :fail })
      raise e
    end

    private

    def google_drive
      @google_drive
    end

    def create_file(db_key:, filename:, file_path:, content_type:)
      file_metadata = Google::Apis::DriveV3::File.new(
        name: filename,
        parents: [ FOLDER_IDS[db_key] ]
      )

      google_drive.create_file(
        file_metadata,
        fields: RETURNED_FILE_METADATA,
        upload_source: file_path,
        content_type:
      )
    end

    def build_google_drive
      google_drive = Google::Apis::DriveV3::DriveService.new
      backup_oauth = Settings.google.api.oauth.backup
      credentials = Google::Auth::UserRefreshCredentials.new(
        client_id: backup_oauth.client_id,
        client_secret: backup_oauth.client_secret,
        refresh_token: backup_oauth.google_drive_refresh_token,
        scope: API_SCOPE
      )

      google_drive.authorization = credentials

      google_drive
    end
  end
end
