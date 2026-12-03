# frozen_string_literal: true

class Users::LegalPoliciesAcceptancesController < ApplicationController
  def accept_all
    accept_policies
  end

  # everything is neccessary for site to work at the moment, nothing is configurable yet.
  def accept_necessary
    accept_policies
  end

  private

  def accept_policies
    accepted_versions = sanitize_acceptance_params.to_h.symbolize_keys
    if accepted_versions.values.any?(&:present?)
      Users::UpdateAcceptedLegalPoliciesService.new(
        user: current_or_guest_user || create_guest_user,
        **accepted_versions
      ).call
    end

    respond_to do |format|
      format.turbo_stream { render "legal_policies_acceptance/remove_popup" }
    end
  end

  def sanitize_acceptance_params
    params.require(:legal_policies_acceptance).permit(
      :accepted_tos_version,
      :accepted_privacy_version,
      :accepted_cookies_version,
    )
  end
end
