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

    it "shows a discarded track as unavailable and lets the buyer remove it" do
      user = create(:user)
      track = create(:track_with_files)
      license = create(:non_exclusive_license, price_cents: 1234)
      track.licenses << license
      item = create(:cart_item, cart: user.cart, product: track, license:)
      track.discard!
      sign_in user, scope: :user

      get cart_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(I18n.t("cart.item_unavailable"), cart_item_path(item))
      expect(response.body).not_to include(license.price.format, I18n.t("cart.show.empty.title"))
      expect(Capybara.string(response.body)).to have_css("button[disabled]", text: I18n.t("cart.show.summary.checkout_button"))

      expect { post checkout_path }.not_to change(Order, :count)
      expect(response).to redirect_to(cart_path)

      expect { delete cart_item_path(item, format: :turbo_stream) }.to change(CartItem, :count).by(-1)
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
