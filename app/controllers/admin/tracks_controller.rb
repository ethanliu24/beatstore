# frozen_string_literal: true

module Admin
  class TracksController < Admin::BaseController
    PAGINATION_LIMIT = 8

    before_action :set_track, only: [ :edit, :update, :destroy ]
    before_action :load_licenses, only: [ :new, :edit, :create, :update ]

    def index
      list_tracks(Track.kept)
    end

    def discarded
      list_tracks(Track.discarded)
    end

    def new
      @track = Track.new
    end

    def edit; end

    def create
      @track = Track.new(sanitize_track_params)

      begin
        if @track.save
          redirect_to track_path(id: @track.slug_param, format: :html),
            notice: t("admin.track.create.success"),
            status: :see_other
        else
          render :new, status: :unprocessable_content
        end
      rescue ArgumentError => e
        @track.errors.add(:base, "Create Failed: #{e}")
        render :new, status: :unprocessable_content
      end
    end

    def update
      @track.with_lock(requires_new: true) { @track.update!(track_update_params) }
      redirect_to track_path(id: @track.slug_param, format: :html),
        notice: t("admin.track.update.success"),
        status: :see_other
    rescue ActiveRecord::RecordInvalid
      render :edit, status: :unprocessable_content
    rescue ArgumentError => e
      @track.errors.add(:base, "Update Failed: #{e}")
      render :edit, status: :unprocessable_content
    end

    def destroy
      @track.discard!

      redirect_to admin_tracks_path, status: :see_other, notice: t("admin.track.destroy.success")
    end

    def restore
      Track.transaction do
        Track.discarded.lock.find(params[:id]).undiscard!
      end

      redirect_to discarded_admin_tracks_path, status: :see_other, notice: t("admin.track.restore.success")
    end

    def hard_delete
      track = Track.discarded.find(params[:id])

      if Tracks::DestroyService.call(track:)
        redirect_to discarded_admin_tracks_path, status: :see_other, notice: t("admin.track.hard_delete.success")
      else
        message = Track.discarded.exists?(track.id) ? :pending_checkout : :track_changed
        redirect_to discarded_admin_tracks_path, status: :see_other, alert: t("admin.track.hard_delete.#{message}")
      end
    end

    private

    def list_tracks(scope)
      @q = scope.order(created_at: :desc).ransack(params[:q], auth_object: current_user)
      queried_tracks = @q.result(distinct: true).includes(:tags)
      @pagy, @tracks = pagy(queried_tracks, limit: PAGINATION_LIMIT)

      if turbo_or_xhr_request?
        render partial: "admin/tracks/list", locals: { tracks: @tracks }
      end
    end

    def set_track
      @track = Track.kept.find(params[:id])
    end

    def load_licenses
      @licenses =
        if @track&.persisted?
          # Fine for now as there won't be a lot of licenses, if want to be optimize use raw sql
          (@track.undiscarded_licenses + License.kept).uniq
        else
          License.kept.order(Arel.sql("default_for_new DESC, created_at DESC"))
        end
    end

    def track_update_params
      attributes = sanitize_track_params
      removal_fields = %i[tagged_mp3 untagged_mp3 untagged_wav track_stems project].index_by { |field| "remove_#{field}" }

      params.require(:track).permit(*removal_fields.keys).each do |key, value|
        field = removal_fields.fetch(key)
        attributes[field] = nil if value == "1" && attributes[field].blank?
      end

      attributes
    end

    def sanitize_track_params
      params.require(:track).permit(
        :title,
        :key,
        :description,
        :bpm,
        :is_public,
        :purchased_exclusively,
        :genre,
        :tagged_mp3,
        :untagged_mp3,
        :untagged_wav,
        :track_stems,
        :project,
        :cover_photo,
        tags_attributes: [ :id, :name, :_destroy ],
        collaborators_attributes: [ :id, :name, :role, :profit_share, :publishing_share, :notes, :_destroy ],
        samples_attributes: [ :id, :name, :artist, :link, :_destroy ],
        license_ids: []
      )
    end
  end
end
