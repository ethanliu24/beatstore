# frozen_string_literal: true

module Recurring
  class ReapDiscardedTracksJob < ApplicationJob
    GRACE_PERIOD = 30.days

    queue_as :low

    def perform
      cutoff = GRACE_PERIOD.ago

      Track.discarded.where(discarded_at: ..cutoff).find_each do |track|
        Tracks::DestroyService.call(track:, discarded_by: cutoff)
      end
    end
  end
end
