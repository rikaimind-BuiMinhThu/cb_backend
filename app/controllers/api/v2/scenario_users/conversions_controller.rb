class Api::V2::ScenarioUsers::ConversionsController < ApplicationController
  include ::Api::V2::RendersResult

  skip_before_action :permision
  skip_before_action :verify_authenticity_token

  def create
    render_result(
      ::Api::V2::ScenarioUsers::RecordConversion.call(
        scenario_id: params.require(:scenario_id),
        bot_type: params.require(:bot_type),
        user_input_id: params.require(:user_input_id)
      )
    )
  rescue ActionController::ParameterMissing => error
    Rails.logger.error(
      "::Api::V2::ScenarioUsers::ConversionsController#create failed scenario_id=#{params[:scenario_id]} " \
      "error=#{error.class}: #{error.message}"
    )
    render_result(::Api::V2::Result.new(body: { error: error.message }, status: :bad_request))
  rescue StandardError => error
    Rails.logger.error("An error occurred: #{error.message}")
    render_result(::Api::V2::Result.internal_error(message: error.message))
  end
end
