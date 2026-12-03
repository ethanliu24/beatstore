# frozen_string_literal: true

require "rails_helper"

RSpec.describe Api::MetricsController, type: :request do
  let(:window) { WindowSize::ONE_DAY }

  backup_results = {
    Metrics::Name::BACKUP_PG_DUMP_RESULT => [ :success, true, false ],
    Metrics::Name::BACKUP_GOOGLE_DRIVE_UPLOAD_RESULT => [ :status, "success", "fail" ],
    Metrics::Name::CLEAN_UP_BACKUP_ARTIFACT_RESULT => [ :status, "success", "fail" ],
    Metrics::Name::PERFORM_SNAPSHOT_BACKUP_RESULT => [ :status, "success", "fail" ]
  }

  context "admin" do
    let(:user) { create(:admin) }

    before do
      sign_in user, scope: :user
    end

    it "should let admins access stripe_checkout_intent" do
      get api_metrics_stripe_checkout_intent_url(window:)
      expect(response).to have_http_status(:ok)
      expect(assigns[:window]).to eq(window)
    end

    it "should let admins access stripe_one_time_payment" do
      get api_metrics_stripe_one_time_payment_url(window:)
      expect(response).to have_http_status(:ok)
      expect(assigns[:window]).to eq(window)
    end

    it "should let admins access order_fulfillment_result" do
      get api_metrics_order_fulfillment_result_url(window:)
      expect(response).to have_http_status(:ok)
      expect(assigns[:window]).to eq(window)
    end

    it "should let admins access metrics_clean_up_finished" do
      get api_metrics_metrics_clean_up_finished_url(window:)
      expect(response).to have_http_status(:ok)
      expect(assigns[:window]).to eq(window)
    end

    backup_results.each do |event_name, (group, success, failure)|
      it "counts #{event_name} by #{group} within the selected window" do
        create_list(:metric, 2, event_name:, tags: { group => success })
        create(:metric, event_name:, tags: { group => failure })
        create(:metric, event_name:, tags: { group => failure }, created_at: 2.days.ago)
        create(:metric, event_name:, tags: {})
        create(:metric, event_name: Metrics::Name::ORDER_FULFILLMENT_RESULT, tags: { group => failure })

        get public_send("api_metrics_#{event_name}_url", window:)

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to eq(success.to_s => 2, failure.to_s => 1)
      end
    end
  end

  shared_examples "should not let non admins visit" do
    it "#stripe_checkout_intent" do
      get api_metrics_stripe_checkout_intent_url(window:)
      expect(response).to have_http_status(:not_found)
    end

    it "#stripe_one_time_payment" do
      get api_metrics_stripe_one_time_payment_url(window:)
      expect(response).to have_http_status(:not_found)
    end

    it "#order_fulfillment_result" do
      get api_metrics_order_fulfillment_result_url(window:)
      expect(response).to have_http_status(:not_found)
    end

    it "#metrics_clean_up_finished" do
      get api_metrics_metrics_clean_up_finished_url(window:)
      expect(response).to have_http_status(:not_found)
    end

    backup_results.each_key do |event_name|
      it "rejects access to #{event_name}" do
        get public_send("api_metrics_#{event_name}_url", window:)

        expect(response).to have_http_status(:not_found)
      end
    end
  end

  context "user is customer" do
    let!(:user) { create(:user) }

    before do
      sign_in user, scope: :user
    end

    include_examples "should not let non admins visit"
  end

  context "user is guest" do
    let!(:user) { create(:guest) }

    before do
      sign_in user, scope: :user
    end

    include_examples "should not let non admins visit"
  end
end
