# frozen_string_literal: true

class ApplicationController < ActionController::Base
  include Pagy::Backend
  include ActiveStorage::SetCurrent
  include UserSession
  include AcceptLegalPolicies

  helper_method :new_policies_for_user

  private

  def turbo_or_xhr_request?
    turbo_frame_request? || request.xhr? || request.format.turbo_stream?
  end
end
