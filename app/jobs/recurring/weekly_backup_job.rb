# frozen_string_literal: true

module Recurring
  class WeeklyBackupJob < ApplicationJob
    queue_as :high

    def perform
      db_keys.each do |db_key|
        BackupDatabaseSnapshotJob.perform_later(db_key:)
      end
    end

    private

    def db_keys
      ActiveRecord::Base.configurations.configs_for(env_name: Rails.env).map(&:name)
    end
  end
end
