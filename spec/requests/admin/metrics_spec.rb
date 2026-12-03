# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::MetricsController, type: :request, admin: true do
  describe "#index" do
    it "should let admin visit the page" do
      get admin_metrics_url
      expect(response).to have_http_status(:ok)
      expect(assigns[:window]).to eq(WindowSize::ONE_DAY)
    end

    it "should set window size to the param passed in" do
      get admin_metrics_url(window: WindowSize::ONE_HOUR)
      expect(assigns[:window]).to eq(WindowSize::ONE_HOUR)
    end

    it "renders the four backup charts in a two-column grid using the selected window" do
      window = WindowSize::ONE_HOUR
      get admin_metrics_url(window:)

      page = Nokogiri::HTML(response.body)
      title = I18n.t("admin.metrics.index.sections.backups")
      backups = page.css("section").find { |section| section.at_css("h2")&.text == title }
      expect(backups).to be_present

      grid = backups.at_css(".grid.grid-cols-2")
      expect(grid).to be_present
      expect(grid.element_children.size).to eq(4)
      expect(grid.text).to include(
        api_metrics_backup_pg_dump_result_path(window:),
        api_metrics_backup_google_drive_upload_result_path(window:),
        api_metrics_clean_up_backup_artifact_result_path(window:),
        api_metrics_perform_snapshot_backup_result_path(window:)
      )
    end
  end

  describe "#dashboards" do
    it "returns a successful Turbo Stream response and assigns default window size if not passed in" do
      get dashboards_admin_metrics_url(format: :turbo_stream),
        headers: { "Accept" => "text/vnd.turbo-stream.html" }

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("text/vnd.turbo-stream.html")
      expect(assigns[:window]).to eq(WindowSize::ONE_DAY)
    end

    it "returns a successful Turbo Stream response and assigns window size in params" do
      get dashboards_admin_metrics_url(format: :turbo_stream),
      params: { window: WindowSize::ONE_HOUR },
      headers: { "Accept" => "text/vnd.turbo-stream.html" }

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("text/vnd.turbo-stream.html")
      expect(assigns[:window]).to eq(WindowSize::ONE_HOUR)
    end
  end

  describe "admin paths authorization test", authorization_test: true do
    it "only allows admin at #show" do
      get admin_metrics_url
      expect(response).to redirect_to(root_path)
    end

    it "only allows admin at #update_quick_stats" do
      get dashboards_admin_metrics_url
      expect(response).to redirect_to(root_path)
    end
  end
end
