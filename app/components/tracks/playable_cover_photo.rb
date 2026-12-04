# frozen_string_literal: true

module Tracks
  class PlayableCoverPhoto < ApplicationComponent
    def initialize(track:, queue_scope:, size: nil, unit: "rem", go_to_track: true, playable: true)
      @track = track
      @queue_scope = queue_scope
      @go_to_track = go_to_track
      @playable = playable
      @size = size&.to_f
      @unit = unit
    end

    private

    attr_reader :track, :queue_scope, :go_to_track, :playable

    def image_size
      return unless @size

      size = ("%g" % @size) + @unit
      "width: #{size}; height: #{size}; min-width: #{size};
      min-height: #{size}; max-width: #{size}; max-height: #{size};"
    end
  end
end
