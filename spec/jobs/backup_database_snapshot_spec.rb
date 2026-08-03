# frozen_string_literal: true

require "rails_helper"

RSpec.describe BackupDatabaseSnapshotJob, type: :job do
  describe "#perform" do
    let(:db_key) { "primary" }

    before do
      allow(BackUps::PerformSnapshotBackupService).to receive(:call)
    end

    it "calls PerformSnapshotBackupService" do
      described_class.perform_now(db_key:)

      expect(BackUps::PerformSnapshotBackupService).to have_received(:call) .with(db_key)
    end
  end
end
