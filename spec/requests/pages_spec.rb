# frozen_string_literal: true

require 'rails_helper'

RSpec.describe PagesController, type: :request do
  describe "GET /" do
    it "shows an empty navbar cart without creating a guest, cart, or policy acceptance" do
      expect {
        get root_path
      }.not_to change { [ User.count, Cart.count, Users::LegalPoliciesAcceptance.count ] }

      expect(response).to have_http_status(:success)
      html = Nokogiri::HTML(response.body)
      expect(html.at_css("#nav_cart_total_price").text).to eq("$0.00")
      expect(html.at_css("#navbar_cart_content").text).to include(I18n.t("cart.nav.empty_title"))
      expect(html.at_css("#legal-policies-acceptance-popup")).to be_present
      expect(session[:guest_user_id]).to be_nil
    end
  end

  describe "GET /licensing" do
    it "returns http success" do
      get licensing_path

      expect(response).to have_http_status(:success)
    end
  end

  describe "GET /terms_of_service" do
    it "returns http success" do
      get terms_of_service_path

      expect(response).to have_http_status(:success)
    end

    it "renders the configured terms of service content" do
      get terms_of_service_path

      expect(response.body).to include("Terms of Service")
    end
  end

  describe "GET /privacy" do
    it "returns http success" do
      get privacy_path

      expect(response).to have_http_status(:success)
    end

    it "renders the configured privacy policy content" do
      get privacy_path

      expect(response.body).to include("Privacy Policy")
    end
  end

  describe "GET /cookies" do
    it "returns http success" do
      get cookies_path

      expect(response).to have_http_status(:success)
    end

    it "renders the configured cookies policy content" do
      get cookies_path

      expect(response.body).to include("Cookies Policy")
    end

    it "shows the policy prompt when a fresh visitor lands directly on the cookie policy" do
      get cookies_path

      expect(response.body).to include('id="legal-policies-acceptance-popup"')
    end
  end
end
