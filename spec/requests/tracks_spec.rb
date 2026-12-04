require 'rails_helper'

RSpec.describe TracksController, type: :request do
  let(:valid_attributes) {
    {
      title: "Valid Track Title",
      key: "C MAJOR",
      bpm: 111,
      genre: Track::GENRES[0]
    }
  }

  let(:invalid_attributes) {
    {
      title: nil,
      artist: ""
    }
  }

  describe "GET /index" do
    it "renders a successful response" do
      Track.create! valid_attributes
      get tracks_url
      expect(response).to be_successful
    end

    it "renders public tracks only" do
      Track.create! valid_attributes.merge({ title: "Private Track", is_public: false })
      track = create(:track_with_files, title: "Public Track")
      track.licenses << create(:non_exclusive_license)

      get tracks_url
      expect(response).to be_successful
      expect(response.body).to include("Public Track")
      expect(response.body).not_to include("Private Track")
    end

    context "renders track list if request is turbo frame request" do
      it "renders only the partial" do
        get tracks_url
        assert_response :success

        get tracks_url, headers: { "Turbo-Frame" => "track-list" }, params: { q: { title_cont: "test" } }

        assert_response :success
        expect(response.body).to include("id=\"no-tracks-message\"")
      end
    end
  end

  describe "GET /show" do
    let(:track) { create(:track_with_files) }
    let(:license) { create(:non_exclusive_license) }
    let(:private_track) { create(:track, is_public: false) }

    before do
      track.licenses << license
    end

    it "renders a successful response" do
      get track_url(id: track.slug_param)
      expect(response).to be_successful
    end

    it "hides and excludes comments by discarded users from the count" do
      create(:comment, entity: track, content: "Visible comment")
      discarded_user = create(:user, email: "discarded@example.com", username: "discarded")
      hidden_comment = create(:comment, entity: track, user: discarded_user, content: "Comment by discarded user")
      discarded_user.discard!

      get track_url(id: track.slug_param)

      expect(response).to be_successful
      expect(response.body).to include("Visible comment")
      expect(response.body).not_to include(hidden_comment.content)
      expect(Capybara.string(response.body)).to have_css(
        "#track-show-comment-title", text: "#{I18n.t('label.comments')} (1)"
      )
    end

    it "caps the number of similar tracks recommended" do
      (TracksController::SIMILAR_TRACKS_RECOMMENDATION_LIMIT + 1).times do |i|
        t = create(:track_with_files, title: "RECOMMENDED_TRACK")
        t.licenses << create(:non_exclusive_license, title: "LICENSE_#{i}")
      end

      get track_url(id: track.slug_param)
      expect(Capybara.string(response.body)).to have_css(
        "[data-track-title='RECOMMENDED_TRACK']",
        count: TracksController::SIMILAR_TRACKS_RECOMMENDATION_LIMIT
      )
    end

    it "doesn't allow non admins to see private tracks" do
      user = create(:user)
      sign_in user, scope: :user

      get track_url(id: private_track.slug_param)
      expect(response).to have_http_status(:not_found)
    end

    it "allows admins to see private tracks" do
      admin = create(:admin)
      sign_in admin, scope: :user

      get track_url(id: private_track.slug_param)
      expect(response).to be_successful
    end

    it "doesn't fetch discarded tracks" do
      get track_url(id: track.slug_param)

      expect(response).to be_successful

      track.discard!
      track.reload
      get track_url(track)

      expect(response).to have_http_status(:not_found)
    end

    it "fetches tracks with the slugified param" do
      get track_url(id: track.slug_param)
      expect(response).to be_successful
    end

    it "redirects to the newest slugified url" do
      slug_param = track.slug_param
      url = track_url(id: slug_param)
      track.update!(title: "New")
      track.reload

      get url

      expect(slug_param).not_to eq(track.slug_param)
      expect(response).to have_http_status(:moved_permanently)
      expect(response).to redirect_to(track_url(id: track.slug_param))
    end

    it "redirects to the slugified url if param id is the original bigint id" do
      get track_path(track)

      expect(response).to have_http_status(:moved_permanently)
      expect(response).to redirect_to(track_url(id: track.slug_param))
    end
  end

  describe "GET /explore" do
    it "renders a successful response" do
      get explore_tracks_url
      expect(response).to be_successful
    end
  end
end
