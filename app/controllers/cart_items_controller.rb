# frozen_string_literal: true

class CartItemsController < ApplicationController
  def create
    cart = current_cart
    cart_item_params = sanitize_cart_item_params.merge(cart:)
    product_id = cart_item_params[:product_id]
    product_type = cart_item_params[:product_type]
    license_id = cart_item_params[:license_id]
    @cart_item = CartItem.new(cart_item_params)

    if cart&.has_item?(license_id:, product_id:, product_type:)
      flash.now[:notice] = t("cart_item.create.has_item")
    elsif save_cart_item
      flash.now[:notice] = t("cart_item.create.success")
    else
      flash.now[:alert] = t("cart_item.create.fail")
    end

    respond_to do |format|
      format.turbo_stream
    end
  end

  def destroy
    cart = current_cart
    raise ActiveRecord::RecordNotFound unless cart

    @cart_item = cart.cart_items.find(params[:id])
    @cart_item.destroy!

    respond_to do |format|
      format.turbo_stream
    end
  end

  private

  def save_cart_item
    return @cart_item.save if @cart_item.cart

    @cart_item.cart = Cart.new
    return false unless @cart_item.valid?

    user = current_or_guest_user
    if user
      Cart.transaction(requires_new: true) do
        @cart_item.cart = user.create_cart!
        @cart_item.save!
      end
    else
      create_guest_user do |guest|
        @cart_item.cart = guest.cart
        @cart_item.save!
      end
    end
    true
  rescue ActiveRecord::RecordInvalid => error
    raise unless error.record == @cart_item

    false
  end

  def sanitize_cart_item_params
    params.require(:cart_item).permit(
      :product_type,
      :product_id,
      :license_id,
      :quantity
    )
  end
end
