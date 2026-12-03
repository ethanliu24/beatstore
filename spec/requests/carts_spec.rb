# frozen_string_literal: true

require "rails_helper"

RSpec.describe CartsController, type: :request do
  describe "GET #show" do
    it "should be a valid page for logged in user" do
      user = create(:user)
      sign_in user, scope: :user

      get cart_path

      expect(response).to have_http_status(:ok)
    end

    it "shows an empty cart to a fresh visitor without creating a guest" do
      expect { get cart_path }.not_to change { [ User.count, Cart.count ] }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(I18n.t("cart.show.empty.title"))
    end
  end

  describe "DELETE #clear" do
    let(:user) { create(:user) }

    it "should clear user's cart" do
      create(:cart_item, cart: user.cart)
      sign_in user, scope: :user
      expect(user.cart.cart_items.count).to eq(1)

      delete clear_cart_path(format: :turbo_stream)

      expect(response).to have_http_status(:ok)
      expect(user.cart.cart_items.count).to eq(0)
    end

    it "clears an anonymous visitor's empty cart without creating a guest" do
      expect {
        delete clear_cart_path(format: :turbo_stream)
      }.not_to change { [ User.count, Cart.count ] }

      expect(response).to have_http_status(:ok)
      expect(session[:guest_user_id]).to be_nil
    end
  end
end
