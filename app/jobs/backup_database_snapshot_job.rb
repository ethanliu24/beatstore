# frozen_string_literal: true

class BackupDatabaseSnapshotJob < ApplicationJob
  queue_as :low

  retry_on BackUps::PerformSnapshotBackupService::SnapshotBackupFailed, attempt: 3

  discard_on ArgumentError

  def perform(db_key:)
    BackUps::PerformSnapshotBackupService.call(db_key)
  end
end
