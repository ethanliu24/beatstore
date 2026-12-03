# frozen_string_literal: true

class OrdersController < ApplicationController
  def index
    @orders = current_orders.order(updated_at: :desc)
  end
end
