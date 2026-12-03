# frozen_string_literal: true

require "rails_helper"

RSpec.describe Tracks::DestroyService, type: :service do
  include ActiveJob::TestHelper

  it "permanently deletes a discarded track and purges its files" do
    track = create(:track_with_files)
    blobs = ActiveStorage::Attachment.where(record: track).includes(:blob).map(&:blob)
    track.discard!

    perform_enqueued_jobs(only: ActiveStorage::PurgeJob) do
      described_class.call(track:)
    end

    expect(Track.exists?(track.id)).to be(false)
    expect(ActiveStorage::Attachment.where(record: track)).to be_empty
    blobs.each do |blob|
      expect(ActiveStorage::Blob.exists?(blob.id)).to be(false)
      expect(blob.service.exist?(blob.key)).to be(false)
    end
    expect(described_class.call(track:)).to be(false)
  end

  it "skips a track that has been restored since it was selected" do
    track = create(:track)
    track.discard!
    Track.find(track.id).undiscard!

    expect(described_class.call(track:)).to be(false)
    expect(track.reload).to be_kept
    expect(track.cover_photo).to be_attached
    expect(ActiveStorage::PurgeJob).not_to have_been_enqueued
  end

  it "rechecks the cutoff if a selected track was restored and discarded again" do
    track = create(:track)
    travel_to(31.days.ago) { track.discard! }
    Track.find(track.id).tap do |current_track|
      current_track.undiscard!
      current_track.discard!
    end

    expect(described_class.call(track:, discarded_by: 30.days.ago)).to be(false)
    expect(track.reload).to be_discarded
    expect(track.cover_photo).to be_attached
    expect(ActiveStorage::PurgeJob).not_to have_been_enqueued
  end

  it "waits for a pending checkout and preserves the completed order's snapshot and files" do
    track = create(:track)
    blob = track.cover_photo.blob
    snapshot = Snapshots::TakeTrackSnapshotService.new(track:).call
    order_item = create(:order_item, product_snapshot: snapshot)
    order_item.preview_image.attach(blob)
    track.discard!

    expect(described_class.call(track:)).to be(false)
    expect(track.reload.cover_photo.blob).to eq(blob)
    expect(ActiveStorage::PurgeJob).not_to have_been_enqueued

    order_item.order.update!(status: :completed)

    perform_enqueued_jobs(only: ActiveStorage::PurgeJob) do
      described_class.call(track:)
    end

    expect(Track.exists?(track.id)).to be(false)
    expect(order_item.reload.product_snapshot).to include("id" => track.id, "title" => track.title)
    expect(order_item.preview_image.blob).to eq(blob)
    expect(blob.service.exist?(blob.key)).to be(true)
  end
end
