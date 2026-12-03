# frozen_string_literal: true

class BackupDatabaseSnapshotJob < ApplicationJob
  queue_as :high

  retry_on BackUps::PerformSnapshotBackupService::SnapshotBackupFailed

  def perform(db_key:)
    BackUps::PerformSnapshotBackupService.call(db_key)
  end
end
