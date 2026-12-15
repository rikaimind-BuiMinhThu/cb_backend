class Api::V2::ScenarioUsers::ScenarioUserResponsesController < ApplicationController
  include ::Api::V2::RendersResult

  skip_before_action :permision
  skip_before_action :verify_authenticity_token
  before_action :set_scenario

  def create
    render_result(::Api::V2::ScenarioUserResponses::CreateRecords.call(client: @client, params: params))
  end

  def create_order
    result = ::Api::V2::Orders::Create.call(scenario: @scenario, client: @client, params: params)
    return if result.nil?

    render_result(result)
  end

  def confirm_order
    render_result(::Api::V2::Orders::Confirm.call(scenario: @scenario, client: @client, params: params))
  end

  def change_order_items
    render_result(::Api::V2::Orders::ChangeItems.call(scenario: @scenario, client: @client, params: params))
  end

  def payment_config
    render_result(::Api::V2::ScenarioUserResponses::PaymentConfig.call(scenario: @scenario))
  end

  def selenium_results
    render_result(
      ::Api::V2::Orders::LexicaStatus.call(
        scenario: @scenario, client: @client, params: params, action: :selenium_results
      )
    )
  end

  def token_failures
    render_result(
      ::Api::V2::Orders::LexicaStatus.call(
        scenario: @scenario, client: @client, params: params, action: :token_failures
      )
    )
  end

  def zeus_config
    render_result(
      ::Api::V2::Orders::LexicaStatus.call(
        scenario: @scenario, client: @client, params: params, action: :zeus_config
      )
    )
  end

  private

  def set_scenario
    @scenario = Scenario.find_by(id: params[:scenario_id])
    if @scenario.blank?
      render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.not_found_2")))
      return
    end

    @client = @scenario.chatbot&.user&.client
  end
end
