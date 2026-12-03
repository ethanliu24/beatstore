# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Users::LegalPoliciesAcceptancesController, type: :request do
  let(:base_params) do
    {
      legal_policies_acceptance: {
        accepted_tos_version: "1.0",
        accepted_privacy_version: "1.0",
        accepted_cookies_version: "1.0"
      }
    }
  end

  shared_examples "legal policies acceptance updates" do
    describe "PUT /accept_all" do
      it "creates/updates acceptance with all versions" do
        put accept_all_users_legal_policies_acceptance_url(format: :turbo_stream), params: base_params

        acceptance = user.reload.legal_policies_acceptance

        expect(response).to have_http_status(200)
        expect(acceptance.user).to eq(user)
        expect(acceptance.tos_version).to eq("1.0")
        expect(acceptance.privacy_version).to eq("1.0")
        expect(acceptance.cookies_version).to eq("1.0")
      end

      it "handles partially filled params" do
        partial_params = {
          legal_policies_acceptance: {
            accepted_tos_version: "1.0",
            accepted_privacy_version: "1.0"
          }
        }

        cookies_before = user.legal_policies_acceptance.cookies_version

        put accept_all_users_legal_policies_acceptance_url(format: :turbo_stream), params: partial_params

        acceptance = user.reload.legal_policies_acceptance

        expect(response).to have_http_status(200)
        expect(acceptance.tos_version).to eq("1.0")
        expect(acceptance.privacy_version).to eq("1.0")
        expect(acceptance.cookies_version).to eq(cookies_before)
      end
    end

    describe "PUT /accept_necessary" do
      it "accepts necessary configs only" do
        put accept_necessary_users_legal_policies_acceptance_url(format: :turbo_stream), params: base_params

        acceptance = user.reload.legal_policies_acceptance

        expect(response).to have_http_status(200)
        expect(acceptance.tos_version).to eq("1.0")
        expect(acceptance.privacy_version).to eq("1.0")
        expect(acceptance.cookies_version).to eq("1.0")
      end

      it "handles partially filled params for necessary configs only" do
        partial_params = {
          legal_policies_acceptance: {
            accepted_tos_version: "1.0"
          }
        }

        privacy_before = user.legal_policies_acceptance.privacy_version
        cookies_before = user.legal_policies_acceptance.cookies_version

        put accept_necessary_users_legal_policies_acceptance_url(format: :turbo_stream), params: partial_params

        acceptance = user.reload.legal_policies_acceptance

        expect(response).to have_http_status(200)
        expect(acceptance.tos_version).to eq("1.0")
        expect(acceptance.privacy_version).to eq(privacy_before)
        expect(acceptance.cookies_version).to eq(cookies_before)
      end
    end
  end

  context "visitor without a guest session" do
    it "creates a guest when the visitor records policy acceptance" do
      expect {
        put accept_necessary_users_legal_policies_acceptance_url(format: :turbo_stream), params: base_params
      }.to change(User.guest, :count).by(1)
        .and change(Users::LegalPoliciesAcceptance, :count).by(1)

      expect(response).to have_http_status(:ok)
      guest = User.guest.find(session[:guest_user_id])
      expect(guest.legal_policies_acceptance).to have_attributes(
        tos_version: "1.0", privacy_version: "1.0", cookies_version: "1.0"
      )
    end

    it "leaves the visitor anonymous when no policy version was submitted" do
      expect {
        put accept_all_users_legal_policies_acceptance_url(format: :turbo_stream),
          params: { legal_policies_acceptance: { accepted_tos_version: "" } }
      }.not_to change { [ User.count, Users::LegalPoliciesAcceptance.count ] }

      expect(response).to have_http_status(:ok)
      expect(session[:guest_user_id]).to be_nil
    end
  end

  describe "cookie prompt" do
    let(:current_versions) { Templates::LegalTemplates.current_versions }
    let(:current_policy_params) do
      {
        legal_policies_acceptance: {
          accepted_tos_version: current_versions.tos,
          accepted_privacy_version: current_versions.privacy,
          accepted_cookies_version: current_versions.cookies
        }
      }
    end

    it "hides the prompt after acceptance and shows it again without the guest session" do
      get root_path
      expect(response.body).to include('id="legal-policies-acceptance-popup"')

      put accept_necessary_users_legal_policies_acceptance_path(format: :turbo_stream), params: current_policy_params
      expect(response).to have_http_status(:ok)
      expect(session[:guest_user_id]).to be_present

      get root_path
      expect(response.body).not_to include('id="legal-policies-acceptance-popup"')

      reset!
      get root_path
      expect(response.body).to include('id="legal-policies-acceptance-popup"')
    end

    it "keeps the prompt visible after adding to the cart until the guest accepts" do
      track = create(:track)
      license = create(:license)
      post cart_items_path(format: :turbo_stream), params: {
        cart_item: { product_id: track.id, product_type: Track.name, license_id: license.id, quantity: 1 }
      }
      guest = User.guest.find(session[:guest_user_id])
      expect(guest.legal_policies_acceptance.cookies_version).to be_blank

      get cart_path
      expect(response.body).to include('id="legal-policies-acceptance-popup"')

      expect {
        put accept_all_users_legal_policies_acceptance_path(format: :turbo_stream), params: current_policy_params
      }.not_to change(User, :count)

      get cart_path
      expect(response.body).not_to include('id="legal-policies-acceptance-popup"')
      expect(guest.legal_policies_acceptance.reload.cookies_version).to eq(current_versions.cookies)
    end

    it "shows the prompt again when the guest's cookie policy version is outdated" do
      put accept_necessary_users_legal_policies_acceptance_path(format: :turbo_stream), params: current_policy_params
      guest = User.guest.find(session[:guest_user_id])
      guest.legal_policies_acceptance.update!(cookies_version: "previous")

      get root_path

      expect(response.body).to include('id="legal-policies-acceptance-popup"')
    end
  end

  context "logged in user" do
    let(:user) { create(:user) }

    before do
      sign_in user, scope: :user
    end

    include_examples "legal policies acceptance updates"
  end

  context "guest user" do
    let(:user) { create(:guest) }

    before do
      allow_any_instance_of(ApplicationController)
        .to receive(:current_or_guest_user)
        .and_return(user)
    end

    include_examples "legal policies acceptance updates"
  end
end
