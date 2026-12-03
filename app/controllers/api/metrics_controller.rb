# frozen_string_literal: true

# https://chartkick.com/
class Api::MetricsController < ApplicationController
  before_action :return_if_not_admin
  before_action :set_window

  def stripe_checkout_intent
    metrics = service(Metrics::Name::STRIPE_CHECKOUT_INTENT).line_chart_metrics.count
    render json: metrics
  end

  def stripe_one_time_payment
    metrics = service(Metrics::Name::STRIPE_ONE_TIME_PAYMENT).line_chart_metrics.count
    render json: metrics
  end

  def order_fulfillment_result
    render json: result_counts(Metrics::Name::ORDER_FULFILLMENT_RESULT, group: :status)
  end

  def metrics_clean_up_finished
    metrics = service(Metrics::Name::METRICS_CLEAN_UP_FINISHED)
      .column_chart_metrics
      .sum("COALESCE((tags->>'num_deleted')::int, 0)")

    render json: metrics
  end

  def backup_pg_dump_result
    render json: result_counts(Metrics::Name::BACKUP_PG_DUMP_RESULT, group: :success)
  end

  def backup_google_drive_upload_result
    render json: result_counts(Metrics::Name::BACKUP_GOOGLE_DRIVE_UPLOAD_RESULT, group: :status)
  end

  def clean_up_backup_artifact_result
    render json: result_counts(Metrics::Name::CLEAN_UP_BACKUP_ARTIFACT_RESULT, group: :status)
  end

  def perform_snapshot_backup_result
    render json: result_counts(Metrics::Name::PERFORM_SNAPSHOT_BACKUP_RESULT, group: :status)
  end

  private

  def result_counts(event_name, group:)
    service(event_name).pie_chart_metrics(group:).count.compact
  end

  def service(event_name)
    Metrics::BuildChartMetricsService.new(event_name:, window: @window)
  end

  def set_window
    @window = params.require(:window)
  end

  def return_if_not_admin
    unless current_user&.admin?
      head :not_found and return
    end
  end
end
