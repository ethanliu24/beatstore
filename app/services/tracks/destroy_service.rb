# frozen_string_literal: true

module Tracks
  class DestroyService
    def self.call(track:, discarded_by: nil)
      Track.transaction do
        scope = Track.discarded
        scope = scope.where(discarded_at: ..discarded_by) if discarded_by
        discarded_track = scope.lock.find_by(id: track.id)
        next false unless discarded_track

        pending_purchases = OrderItem.joins(:order).merge(Order.pending)
          .where(product_type: Track.name)
          .where("product_snapshot @> ?", { id: discarded_track.id }.to_json)
        next false if pending_purchases.exists?

        discarded_track.destroy!
      end
    end
  end
end
