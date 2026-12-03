# frozen_string_literal: true

require "rails_helper"

RSpec.describe Recurring::ReapDiscardedTracksJob, type: :job do
  include ActiveJob::TestHelper

  it "purges expired tracks and preserves kept, restored, and recently discarded tracks" do
    now = Time.current.change(usec: 0)
    expired = create(:track)
    restored = create(:track)
    recent = create(:track)
    kept = create(:track)
    expired_cover = expired.cover_photo.blob

    travel_to(now - 30.days) do
      expired.discard!
      restored.discard!
    end
    travel_to(now - 29.days) { recent.discard! }
    restored.undiscard!

    travel_to(now) do
      perform_enqueued_jobs(only: ActiveStorage::PurgeJob) { described_class.perform_now }
    end

    expect(Track.exists?(expired.id)).to be(false)
    expect(ActiveStorage::Blob.exists?(expired_cover.id)).to be(false)
    expect(expired_cover.service.exist?(expired_cover.key)).to be(false)
    expect(recent.reload).to be_discarded
    expect(restored.reload).to be_kept
    expect(kept.reload).to be_kept
    [ recent, restored, kept ].each do |track|
      blob = track.cover_photo.blob
      expect(blob.service.exist?(blob.key)).to be(true)
    end
  end

  it "retries eligibility on a later run after a pending checkout completes" do
    track = create(:track)
    order_item = create(:order_item, product_snapshot: { id: track.id })
    travel_to(31.days.ago) { track.discard! }

    described_class.perform_now

    expect(track.reload).to be_discarded
    expect(track.cover_photo).to be_attached
    expect(ActiveStorage::PurgeJob).not_to have_been_enqueued

    order_item.order.update!(status: :completed)

    perform_enqueued_jobs(only: ActiveStorage::PurgeJob) { described_class.perform_now }

    expect(Track.exists?(track.id)).to be(false)
    expect(order_item.reload.product_snapshot).to include("id" => track.id)
    expect { described_class.perform_now }.not_to have_enqueued_job(ActiveStorage::PurgeJob)
  end
end
