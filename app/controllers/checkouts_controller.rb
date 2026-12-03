# frozen_string_literal: true

class CheckoutsController < ApplicationController
  # Creates a checkout session
  def create
    cart = current_cart
    return redirect_to cart_path, status: :see_other if cart.nil? || cart.available_items.empty?

    accept_latest_tos_policy!
    accept_latest_privacy_policy!

    create_order_and_order_items(
      cart:,
      payment_processor: Transaction.payment_processors[:stripe],
      currency: "USD"
    )

    metadata = {
      order_id: @order.id,
      user_id: @order.user_id
    }

    Metric.track(Metrics::Name::STRIPE_CHECKOUT_INTENT, tags: metadata)

    session = Stripe::Checkout::Session.create({
      line_items: line_items,
      mode: "payment",
      success_url: success_checkout_url,
      cancel_url: cancel_checkout_url,
      metadata:
    })

    redirect_to session.url, status: :see_other, allow_other_host: true
  end

  def success; end

  def cancel; end

  private

  def create_order_and_order_items(cart:, payment_processor:, currency:)
    @order = Order.create!(
      user: cart.user,
      status: Order.statuses[:pending],
      subtotal_cents: cart.total_items_price_cents,
      currency:
    )

    # The 0 is tempory, will be updated once stripe webhook comes in with total charged amount
    Transaction.create!(
      order: @order,
      status: Transaction.statuses[:pending],
      amount_cents: 0,
      currency:,
      payment_processor:
    )

    @order_items = cart.available_items.map do |item|
      product_snapshot = case item.product_type
      when Track.name
        Snapshots::TakeTrackSnapshotService.new(track: item.product).call
      else
        {}
      end

      OrderItem.create!(
        order: @order,
        quantity: item.quantity,
        unit_price_cents: item.license.price_cents,
        currency: item.license.currency.presence || "USD",
        product_type: item.product_type,
        product_snapshot: product_snapshot,
        license_snapshot: Snapshots::TakeLicenseSnapshotService.new(license: item.license).call,
        is_immutable: false
      )
    end
  end

  def line_items
    @order_items.map do |item|
      product_name = case item.product_type
      when Track.name
        item.product_snapshot["title"]
      else
        ""
      end

      {
        price_data: {
          currency: item.currency,
          unit_amount: item.unit_price_cents,
          product_data: {
            name: product_name,
            description: item.license_snapshot["title"],
            images: []  # TODO public url
          }
        },
        quantity: item.quantity
      }
    end
  end
end
