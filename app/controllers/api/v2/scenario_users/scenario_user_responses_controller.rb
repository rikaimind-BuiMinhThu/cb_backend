class Api::V2::ScenarioUsers::ScenarioUserResponsesController < ApplicationController
  skip_before_action :permision
  skip_before_action :verify_authenticity_token
  before_action :set_scenario

  def create
    if !!@client && params[:user_id].present?
      Lexica::ScenarioOrder.sanitize_card_params!(params) if @client.lexica?
      scenario_user_responses = ScenarioUserResponse.build_record(params)
      scenario_user_responses.each(&:save!) if scenario_user_responses.present?
      render json: { code: 1, data: scenario_user_responses }
    else
      render json: { code: 0, data: [] }
    end
  end

  def create_order
    result = Api::V2::Orders::Create.call(scenario: @scenario, client: @client, params: params)
    return if result.nil?

    render json: result.body, status: result.status
  end

  def confirm_order
    result = Api::V2::Orders::Confirm.call(scenario: @scenario, client: @client, params: params)
    render json: result.body, status: result.status
  end

  def change_order_items
    result = Api::V2::Orders::ChangeItems.call(scenario: @scenario, client: @client, params: params)
    render json: result.body, status: result.status
  end

  def payment_config
    credentials = @scenario.subsc_store_api_credentials
    if credentials.blank?
      return render json: { code: 2, message: "サブスクストア API設定をシナリオで選択してください" }, status: :unprocessable_entity
    end

    config = SubscStore::PaymentConfig.new(SubscStore::HttpClient.new(credentials)).public_tokenize_config
    render json: { code: 1, data: config }
  rescue SubscStore::Error => e
    Rails.logger.error("Api::V2::ScenarioUsers::ScenarioUserResponsesController#payment_config failed scenario_id=#{params[:scenario_id]} error=#{e.class}: #{e.message}")
    render json: { code: 2, message: e.message }, status: :unprocessable_entity
  end

  def selenium_results
    render Lexica::ScenarioOrder.status(@scenario, @client, params)
  end

  def token_failures
    render Lexica::ScenarioOrder.token_failure(@scenario, @client, params)
  end

  def zeus_config
    render Lexica::ScenarioOrder.zeus_config(@scenario, @client)
  end

  private

  def set_scenario
    @scenario = Scenario.find_by(id: params[:scenario_id])
    if @scenario.blank?
      render json: { code: 2, message: "not found" }, status: :not_found
      return
    end

    @client = @scenario.chatbot&.user&.client
  end
end