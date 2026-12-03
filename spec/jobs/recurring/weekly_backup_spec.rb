# frozen_string_literal: true

require "rails_helper"

RSpec.describe Recurring::WeeklyBackupJob, type: :job do
  describe "#perform" do
    let(:primary_config) { instance_double(ActiveRecord::DatabaseConfigurations::HashConfig, name: "primary") }
    let(:cache_config) { instance_double(ActiveRecord::DatabaseConfigurations::HashConfig, name: "cache") }
    let(:queue_config) { instance_double(ActiveRecord::DatabaseConfigurations::HashConfig, name: "queue") }

    before do
      allow(ActiveRecord::Base.configurations)
        .to receive(:configs_for)
        .with(env_name: Rails.env)
        .and_return([ primary_config, cache_config, queue_config ])

      allow(BackupDatabaseSnapshotJob)
        .to receive(:perform_later)
    end

    it "enqueues a backup job for each database" do
      described_class.perform_now

      expect(BackupDatabaseSnapshotJob)
        .to have_received(:perform_later)
        .with(db_key: "primary")

      expect(BackupDatabaseSnapshotJob)
        .to have_received(:perform_later)
        .with(db_key: "cache")

      expect(BackupDatabaseSnapshotJob)
        .to have_received(:perform_later)
        .with(db_key: "queue")
    end

    it "enqueues one job per database configuration" do
      described_class.perform_now

      expect(BackupDatabaseSnapshotJob)
        .to have_received(:perform_later)
        .exactly(3).times
    end
  end
end
