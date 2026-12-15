class Api::V2::ScenarioUsers::ScenarioUserResponsesMessageController < ApplicationController
  include ::Api::V2::RendersResult

  skip_before_action :permision
  skip_before_action :verify_authenticity_token
  before_action :set_scenario

  rescue_from ActionController::ParameterMissing, with: :handle_missing_param

  def create
    render_result(
      ::Api::V2::ScenarioUserResponses::CreateMessages.call(
        scenario_id: params[:scenario_id],
        user_id: params[:user_id],
        msgs: params[:msgs]
      )
    )
  end

  private

  def response_params
    params.require(:scenario_id)
    params.require(:user_id)
    params.permit(:scenario_id, :user_id, msgs: [:id, :type])
  end

  def handle_missing_param(exception)
    Rails.logger.error(
      "::Api::V2::ScenarioUsers::ScenarioUserResponsesMessageController failed " \
      "scenario_id=#{params[:scenario_id]} error=#{exception.class}: #{exception.message}"
    )
    render_result(::Api::V2::Result.bad_request(message: I18n.t("api.v2.messages.missing_parameter", param: exception.param)))
  end

  def set_scenario
    @scenario = Scenario.find_by_id(params[:scenario_id])
    @client = @scenario.chatbot&.user&.client
  end
end
