# frozen_string_literal: true

require "rails_helper"
require "pdf/reader"

RSpec.describe Users::PurchasesController, type: :request do
  describe "GET /users/purchases" do
    let(:user) { create(:user) }
    let(:other_user) { create(:admin) }

    before do
      sign_in user, scope: :user
    end

    it "returns order items from completed orders" do
      completed_order = create(:order, user:)
      pending_order = create(:order, user:)
      item1 = create(:order_item, order: completed_order)
      _item2 = create(:order_item, order: pending_order)

      completed_order.update!(status: Order.statuses[:completed])

      get users_purchases_path

      expect(response).to have_http_status(:ok)
      expect(assigns(:purchases)).to match_array([ item1 ])
    end

    it "keeps the purchase, files, and contract available after the track is discarded" do
      track = create(:track_with_files)
      license = create(:non_exclusive_license, contract_details: {
        delivers_mp3: true,
        document_template: "# License for {{ PRODUCT_TITLE }}"
      })
      order = create(:order, user:)
      create(:payment_transaction, order:)
      item = create(:order_item, order:,
        product_snapshot: Snapshots::TakeTrackSnapshotService.new(track:).call,
        license_snapshot: Snapshots::TakeLicenseSnapshotService.new(license:).call)
      session = build(:stripe_checkout_session_completed_event).data.object
      input = FulfillOrderService::Input.build_from_stripe_checkout_session(order:, session:)
      FulfillOrderService.call(input:)

      track.discard!

      item.reload
      expect(item.preview_image).to be_attached
      file = item.files.sole

      get users_purchases_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(track.title, file.filename.to_s)

      get download_product_item_path(id: order.id, item_id: item.id, file_id: file.id)

      expect(response).to have_http_status(:ok)
      expect(response.body.b).to eq(File.binread(file_fixture("tracks/untagged_mp3.mp3")))

      get download_order_item_contract_path(item.id)

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq("application/pdf")
      expect(PDF::Reader.new(StringIO.new(response.body)).pages.first.text).to include(track.title)
    end

    it "excludes other users' purchases" do
      other_order = create(:order, user: other_user)
      _foreign_item = create(:order_item, order: other_order)
      other_order.update!(status: Order.statuses[:completed])

      get users_purchases_path

      expect(assigns(:purchases)).to be_empty
    end

    it "orders purchases by order creation desc" do
      older_order = create(:order, user:, created_at: 2.days.ago)
      newer_order = create(:order, user:, created_at: 1.hour.ago)
      old_item = create(:order_item, order: older_order)
      new_item = create(:order_item, order: newer_order)

      older_order.update!(status: Order.statuses[:completed])
      newer_order.update!(status: Order.statuses[:completed])

      get users_purchases_path

      expect(assigns(:purchases)).to eq([ new_item, old_item ])
    end
  end
end
