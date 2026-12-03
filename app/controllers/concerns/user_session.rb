# frozen_string_literal: true

module UserSession
  extend ActiveSupport::Concern

  included do
    before_action :store_previous_location, if: :storable_location?

    helper_method :current_or_guest_user, :current_cart
  end

  def current_or_guest_user
    return guest_user unless current_user

    transfer_guest_to_user
    current_user
  end

  def current_cart
    current_or_guest_user&.cart
  end

  def after_sign_in_path_for(resource)
    stored_location_for(resource) || root_path
  end

  def after_sign_out_path_for(resource)
    root_path
  end

  private

  def guest_user
    guest_id = session[:guest_user_id]
    return unless guest_id

    @cached_guest_user ||= User.guest.find_by(id: guest_id)
    session.delete(:guest_user_id) unless @cached_guest_user
    @cached_guest_user
  end

  def current_orders
    current_or_guest_user&.orders || Order.none
  end

  def storable_location?
    request.get? &&
    is_navigational_format? &&
    !devise_controller? &&
    !request.xhr? &&
    !user_signed_in?
  end

  def store_previous_location
    store_location_for(:user, request.fullpath)
  end

  def transfer_guest_to_user
    guest_id = session[:guest_user_id]
    return unless current_user && guest_id

    User.transaction do
      guest = User.guest.lock.find_by(id: guest_id)
      next unless guest && guest != current_user

      guest.cart&.cart_items&.find_each do |item|
        cart = current_user.cart || current_user.create_cart!
        existing = cart.cart_items.find_by(
          product_type: item.product_type,
          product_id: item.product_id,
          license_id: item.license_id
        )

        # TODO should increment quantity for items that should be incremented.
        # Track or Kit should not be incremented.
        unless existing
          item.update!(cart_id: cart.id)
        else
          item.destroy!
        end
      end

      guest.orders.update_all(user_id: current_user.id)
      guest.destroy!
    end

    session.delete(:guest_user_id)
    @cached_guest_user = nil
  end

  def create_guest_user
    suffix = SecureRandom.uuid
    username = Users::GenerateUsernameService.new.generate_from_display_name("guest-#{suffix}")
    pw = SecureRandom.hex(16)
    guest = User.new(
      username:,
      display_name: username,
      role: User.roles[:guest],
      email: "#{username}@#{Settings.host}.com",
      password: pw,
      password_confirmation: pw,
      confirmed_at: Time.current
    )

    User.transaction(requires_new: true) do
      guest.save!(validate: false)
      yield guest if block_given?
    end
    session[:guest_user_id] = guest.id
    @cached_guest_user = guest
  end
end
