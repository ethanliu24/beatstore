# frozen_string_literal: true

class CartsController < ApplicationController
  def show; end

  def clear
    current_cart&.clear

    flash.now[:notice] = t("cart.clear.success")
  end
end
