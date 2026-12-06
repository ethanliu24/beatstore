# frozen_string_literal: true

require "rails_helper"

RSpec.describe BackUps::PerformSnapshotBackupService do
  subject(:service) { described_class }

  let(:db_key) { Rails.env }
  let(:env_config) { Rails.configuration.database_configuration[Rails.env] }
  let(:backup) {
    BackUps::DumpDatabaseService::Result.new(
      success: true,
      filename: "backup.dump",
      content_type: "application/octet-stream",
      path: ".",
    )
  }
  let(:file) { instance_double(Google::Apis::DriveV3::File) }
  let(:backup_service) { instance_double(BackUps::DumpDatabaseService, perform: backup) }
  let(:upload_service) { instance_double(BackUps::UploadToCloudService, call: file) }

  before do
    allow(BackUps::DumpDatabaseService)
      .to receive(:new)
      .with(env_config)
      .and_return(backup_service)

    allow(BackUps::UploadToCloudService).to receive(:instance).and_return(upload_service)

    allow(BackUps::CleanUpBackupArtifactsService)
      .to receive(:call)

    allow(Rails.error).to receive(:report)
  end

  describe "#call" do
    context "when database config does not exist" do
      before do
        allow(Rails.configuration).to receive(:database_configuration)
          .and_return(Rails.env => {})
      end

      it "returns nil" do
        expect(service.call(db_key)).to be_nil
      end

      it "does not attempt a backup" do
        service.call(db_key)

        expect(BackUps::DumpDatabaseService).not_to have_received(:new)
      end
    end

    context "when backup succeeds" do
      it "uploads the backup" do
        service.call(db_key)

        expect(upload_service)
          .to have_received(:call)
          .with(backup, db_key: db_key)
      end

      it "cleans up backup artifacts" do
        service.call(db_key)

        expect(BackUps::CleanUpBackupArtifactsService)
          .to have_received(:call)
          .with(backup)
      end

      it "emits success metric" do
        expect {
          service.call(db_key)
        }.to change(Metric, :count).by(1)

        metric = Metric.last
        expect(metric.name).to eq(Metrics::Name::PERFORM_SNAPSHOT_BACKUP_RESULT)
        expect(metric.tags["status"]).to eq("success")
        expect(metric.tags["db_key"]).to eq(db_key)
      end
    end

    context "when backup fails" do
      before do
        allow(backup).to receive(:ok?).and_return(false)
        allow(backup).to receive(:error).and_return("pg_dump: server version mismatch\npg_dump: server 18; client 17\n")
      end

      it "reports the dump failure" do
        service.call(db_key)

        expect(Rails.error).to have_received(:report).with(
          an_instance_of(described_class::SnapshotBackupFailed)
        ) do |reported|
          expect(reported.message).to eq(
            "pg_dump: server version mismatch\npg_dump: server 18; client 17"
          )
        end
      end

      it "does not upload" do
        service.call(db_key)

        expect(upload_service).not_to have_received(:call)
      end

      it "skips cleanup when there is no successful dump" do
        service.call(db_key)

        expect(BackUps::CleanUpBackupArtifactsService).not_to have_received(:call)
      end

      it "increments failed metrics" do
        expect {
          service.call(db_key)
        }.to change(Metric, :count).by(1)

        metric = Metric.last
        expect(metric.name).to eq(Metrics::Name::PERFORM_SNAPSHOT_BACKUP_RESULT)
        expect(metric.tags["status"]).to eq("fail")
        expect(metric.tags["db_key"]).to eq(db_key)
      end
    end

    context "when upload raises an exception" do
      let(:error) { StandardError.new("upload failed") }

      before do
        allow(upload_service).to receive(:call).and_raise(error)
      end

      it "reports the upload failure with the original cause" do
        service.call(db_key)

        expect(Rails.error).to have_received(:report).with(
          an_instance_of(described_class::SnapshotBackupFailed)
        ) do |reported|
          expect(reported.message).to eq("upload failed")
          expect(reported.cause).to equal(error)
        end
      end

      it "still cleans up artifacts" do
        service.call(db_key)

        expect(BackUps::CleanUpBackupArtifactsService).to have_received(:call).with(backup)
      end
    end
  end
end
