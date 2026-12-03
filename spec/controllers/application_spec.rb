# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ApplicationController, type: :controller do
  controller do
    def index
      render plain: current_or_guest_user&.id
    end
  end

  let(:user) { create(:user) }

  describe "#current_or_guest_user" do
    it "returns current_user if logged in" do
      allow(controller).to receive(:current_user).and_return(user)
      get :index

      expect(response.body).to eq(user.id.to_s)
    end

    it "leaves a visitor without a guest session anonymous" do
      expect { get :index }.not_to change(User, :count)

      expect(response.body).to be_empty
      expect(session[:guest_user_id]).to be_nil
    end

    it "reuses the guest from the session" do
      guest = create(:guest)
      session[:guest_user_id] = guest.id

      expect { get :index }.not_to change(User, :count)

      expect(response.body).to eq(guest.id.to_s)
      expect(session[:guest_user_id]).to eq(guest.id)
    end

    it "clears a stale session without creating a replacement guest" do
      session[:guest_user_id] = -1

      expect { get :index }.not_to change(User, :count)

      expect(response.body).to be_empty
      expect(session[:guest_user_id]).to be_nil
    end

    it "destroys guest user when logging in" do
      guest = create(:guest)
      user = create(:user)

      allow(controller).to receive(:current_user).and_return(user)
      session[:guest_user_id] = guest.id

      expect {
        get :index
      }.to change(User, :count).by(-1)

      expect(session[:guest_user_id]).to be_nil
      expect(response.body).to eq(user.id.to_s)
    end
  end

  describe "transfer_guest_to_user" do
    it "moves the guest's cart items and orders to the signed-in user" do
      guest = create(:guest)
      cart = guest.cart
      cart_item = create(:cart_item, cart:)
      order = create(:order, user: guest)
      order_item = create(:order_item, order:)
      transaction = create(:payment_transaction, order:)

      user = create(:user)
      existing_item = create(:cart_item, cart: user.cart, license: create(:license, title: "T"))

      allow(controller).to receive(:current_user).and_return(user)
      session[:guest_user_id] = guest.id

      expect {
        get :index
      }.to change(User, :count).by(-1)

      expect(user.cart.cart_items).to contain_exactly(existing_item, cart_item)
      expect(user.orders.find(order.id).order_items).to include(order_item)
      expect(user.orders.find(order.id).payment_transaction).to eq(transaction)
      expect(Cart.find_by(id: cart.id)).to be_nil
      expect(User.find_by(id: guest.id)).to be_nil
      expect(session[:guest_user_id]).to be_nil
    end

    it "does not transfer the same track with same license" do
      track = create(:track)
      license = create(:license)

      guest = create(:guest)
      guest_item = create(:cart_item, cart: guest.cart, product: track, license:)
      user = create(:user)
      cart_item_user = create(:cart_item, cart: user.cart, product: track, license:)

      allow(controller).to receive(:current_user).and_return(user)
      session[:guest_user_id] = guest.id

      expect(guest.cart.cart_items.count).to eq(1)
      expect(user.cart.cart_items.count).to eq(1)

      expect {
        get :index
      }.to change(User, :count).by(-1)

      expect(user.cart.cart_items.count).to eq(1)
      expect(user.cart.cart_items.first).to eq(cart_item_user)
      expect(CartItem.exists?(guest_item.id)).to be(false)
    end
  end
end
