class Api::V2::SubscStoreApiJob
  include Sidekiq::Worker

  def perform(scenario_id, user_id, credit_card = {})
    selenium_result = nil
    scenario = Scenario.find(scenario_id)
    client = scenario.chatbot&.user&.client
    conversations = scenario.scenario_user_responses.where(user_input_id: user_id)
    selenium_result = ScenarioUserResponseSeleniumResult.find_by(user_input_id: user_id)

    raise ::Api::V2::SubscStore::Error, "Client is missing" if client.blank?
    credentials = scenario.subsc_store_api_credentials
    raise ::Api::V2::SubscStore::Error, "SubscStore API credentials are missing" if credentials.blank?

    purchase = ::Api::V2::SubscStore::Purchase.new(credentials)
    payload = ::Api::V2::SubscStore::OrderPayloadBuilder.new(
      scenario,
      conversations,
      credit_card: normalize_credit_card(credit_card),
      payment_config: purchase.payment_config
    ).build

    create_result = purchase.create(payload)
    if create_result["success"] == false
      mapper = ::Api::V2::SubscStore::ConfirmDisplayMapper.new(
        confirm_result: create_result,
        payload: payload,
        scenario: scenario,
        payment_config: purchase.payment_config
      )
      message = mapper.error_message.presence || "注文を作成できませんでした"
      log_create_order_call(
        client: client,
        scenario: scenario,
        user_id: user_id,
        payload: payload,
        response_body: create_result,
        success: false,
        error_message: message
      )
      raise ::Api::V2::SubscStore::Error.new(message, body: create_result)
    end
    meta = purchase.created_order_meta(create_result)
    order = Order.find_by(scenario_id: scenario.id, user_input_id: user_id)
    order&.update!(
      external_order_id: meta[:order_id].to_s.presence,
      external_order_uid: meta[:order_uid].to_s.presence
    )
    result = meta.merge(create: create_result)
    log_create_order_call(
      client: client,
      scenario: scenario,
      user_id: user_id,
      payload: payload,
      response_body: create_result,
      success: true
    )

    selenium_result&.update!(result: :done, end_time: DateTime.now, last_step_no: 2)
    result
  rescue => e
    Rails.logger.error("[::Api::V2::SubscStoreApiJob] #{e.class}: #{e.message}")
    Rails.logger.error(e.backtrace&.join("\n"))
    selenium_result&.update!(result: :error, end_time: DateTime.now, last_step_no: 2)
    if e.is_a?(::Api::V2::SubscStore::Error) && !(defined?(create_result) && create_result.is_a?(Hash) && create_result["success"] == false)
      log_create_order_call(
        client: client,
        scenario: scenario,
        user_id: user_id,
        payload: defined?(payload) ? payload : {},
        response_body: e.respond_to?(:body) ? (e.body.presence || { "message" => e.message }) : { "message" => e.message },
        success: false,
        http_status: e.respond_to?(:status) ? e.status : nil,
        error_message: e.message
      )
    elsif !e.is_a?(::Api::V2::SubscStore::Error)
      log_create_order_call(
        client: client,
        scenario: scenario,
        user_id: user_id,
        payload: defined?(payload) ? payload : {},
        response_body: { "message" => e.message },
        success: false,
        error_message: e.message
      )
    end
    raise
  end

  private

  def normalize_credit_card(credit_card)
    return credit_card if credit_card.is_a?(Hash)
    return JSON.parse(credit_card) if credit_card.is_a?(String) && credit_card.present?

    {}
  rescue JSON::ParserError
    {}
  end

  def log_create_order_call(client:, scenario:, user_id:, payload:, response_body:, success:, http_status: nil, error_message: nil)
    return if client.blank? || scenario.blank?

    ::Api::V2::SubscStore::ApiCallLogger.record!(
      client: client,
      scenario: scenario,
      user_input_id: user_id,
      api_action: "create_order",
      offer_kind: "base",
      http_method: "POST",
      path: "/purchase/create_order",
      request_body: payload,
      response_body: response_body,
      success: success,
      http_status: http_status,
      error_message: error_message
    )
  end
end
