class Api::V2::ScenarioUsers::ScenarioUserResponsesStatusController < ApplicationController
  include ::Api::V2::RendersResult

  skip_before_action :permision
  skip_before_action :verify_authenticity_token
  before_action :set_scenario

  rescue_from ActionController::ParameterMissing, with: :handle_missing_param

  def create
    render_result(
      ::Api::V2::ScenarioUserResponses::UpsertStatus.call(
        scenario_id: response_params[:scenario_id],
        user_input_id: response_params[:user_input_id],
        status: response_params[:status],
        mode: :create
      )
    )
  end

  def update
    render_result(
      ::Api::V2::ScenarioUserResponses::UpsertStatus.call(
        scenario_id: response_params[:scenario_id],
        user_input_id: response_params[:user_input_id],
        status: response_params[:status],
        mode: :update
      )
    )
  end

  private

  def response_params
    params.require(:scenario_id)
    params.require(:user_input_id)
    params.require(:status)
    params.permit(:scenario_id, :user_input_id, :status)
  end

  def handle_missing_param(exception)
    Rails.logger.error(
      "::Api::V2::ScenarioUsers::ScenarioUserResponsesStatusController failed " \
      "scenario_id=#{params[:scenario_id]} error=#{exception.class}: #{exception.message}"
    )
    render_result(::Api::V2::Result.bad_request(message: I18n.t("api.v2.messages.missing_parameter", param: exception.param)))
  end

  def set_scenario
    @scenario = Scenario.find_by_id(params[:scenario_id])
    @client = @scenario.chatbot&.user&.client
  end
end
