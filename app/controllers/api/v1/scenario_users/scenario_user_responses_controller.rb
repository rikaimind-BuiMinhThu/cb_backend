class Api::V1::ScenarioUsers::ScenarioUserResponsesController < ApplicationController
  skip_before_action :permision
  skip_before_action :verify_authenticity_token
  before_action :set_scenario

  def create
    if !!@client && params[:user_id].present?
      Lexica::ScenarioOrder.sanitize_card_params!(params) if @client.lexica?
      security = ParamSecurity.config_for(@scenario)
      if ParamSecurity.encrypt_mode?(security) && params[:message].present?
        message = params[:message]
        message_hash = message.respond_to?(:to_unsafe_h) ? message.to_unsafe_h : message
        decrypted = ParamSecurity.decrypt_tree!(message_hash.deep_dup, security)
        params[:message] = decrypted.with_indifferent_access
      end
      scenario_user_responses = ScenarioUserResponse.build_record(params)
      scenario_user_responses.each(&:save!) if scenario_user_responses.present?
      render json: {
        code: 1,
        data: ParamSecurity.outbound_records(scenario_user_responses, security),
      }
    else
      render json: { code: 0, data: [] }
    end
  rescue ParamSecurity::Error => error
    render json: { code: 0, error: error.code, message: error.message }, status: 422
  end

  def create_order
    if @client&.lexica?
      payload = Lexica::ScenarioOrder.start!(@scenario, @client, params)
      return if payload.nil?

      record_report_conversion if payload.dig(:json, :message) == "queued"
      return render payload
    end

    unless params[:user_id].present?
      return render json: { code: 0, message: "user_id is required" }
    end

    if @client&.subsc_store? && @scenario.execution_policy_fukushashiki?
      record_report_conversion
      return render json: { code: 1, execution_policy: @scenario.execution_policy, message: "skip automation" }
    end
    if @client&.subsc_store? && @scenario.execution_policy_api? && !@scenario.subsc_store_api_ready?
      return render json: {
        code: 2,
        message: "サブスクストア API設定をシナリオで選択してください"
      }, status: :unprocessable_entity
    end

    selenium_result = ScenarioUserResponseSeleniumResult.for_visitor(@scenario.id, params[:user_id]).first
    if selenium_result.present?
      if @client&.subsc_store? && @scenario.execution_policy_api? && selenium_result.error?
        selenium_result.destroy
        Order.where(scenario_id: @scenario.id, user_input_id: params[:user_id]).delete_all
      else
        return render json: { code: 1, message: "already started" }
      end
    end

    ScenarioUserResponseSeleniumResult.create!(
      scenario_id: @scenario.id,
      chatbot_id: @scenario.chatbot_id,
      client_id: @scenario.chatbot&.user&.client_id,
      user_input_id: params[:user_id],
      last_step_no: 0,
      last_step_description: "",
      start_time: DateTime.now,
      result: :running,
    )
    bot_type = params[:bot_type]
    if @client.tamago_repeat? || @client.subsc_store? || @client.shopify? || @client.ec_force? || @client.repeat_plus?
      if @client.ec_force?
        bot_type = 'web'
      end
      begin
        Order.create!(
          client_id: @scenario.chatbot&.user&.client_id,
          scenario_id: @scenario.id,
          user_input_id: params[:user_id],
          bot_type: bot_type,
        )
      rescue ActiveRecord::RecordNotUnique
        # Unique (client, scenario, user) — idempotent on retry.
      end
      if @client.tamago_repeat?
        TamagoScenarioJob.perform_async(params[:scenario_id], params[:user_id])
      elsif @client.subsc_store?
        dispatch_subsc_store_order
      elsif @client.shopify?
        ShopifyJob.perform_async(params[:scenario_id], params[:user_id])
      elsif @client.ec_force?
        EcForceJob.perform_async(params[:scenario_id], params[:user_id])
      elsif @client.repeat_plus?
        RepeatPlusJob.perform_async(params[:scenario_id], params[:user_id])
      end
      # Shopify CVR is written by the payment webhook, not create_order.
      record_report_conversion unless @client.shopify?
      order = Order.find_by(scenario_id: @scenario.id, user_input_id: params[:user_id])
      render json: {
        code: 1,
        execution_policy: @scenario.execution_policy,
        upsell_available: @client.subsc_store? && @scenario.execution_policy_api? && @scenario.upsell_available?,
        external_order_id: order&.external_order_id
      }
    else
      render json: { code: 1, message: "not create order" }
    end
  rescue SubscStore::Error => e
    render json: { code: 2, message: e.message }, status: :unprocessable_entity
  rescue StandardError => e
    render json: { code: 2, message: e.message }, status: :unprocessable_entity
  end

  def confirm_order
    unless params[:user_id].present?
      return render json: { code: 0, message: "user_id is required" }
    end
    unless @client&.subsc_store?
      return render json: { code: 2, message: "confirm_order is only for subsc_store" }, status: :unprocessable_entity
    end
    unless @scenario.execution_policy_api?
      return render json: { code: 2, message: "confirm_order is only for API mode" }, status: :unprocessable_entity
    end
    unless @scenario.subsc_store_api_ready?
      return render json: { code: 2, message: "サブスクストア API設定をシナリオで選択してください" }, status: :unprocessable_entity
    end

    purchase, payload = build_subsc_store_purchase
    result = purchase.confirm(payload)
    mapper = SubscStore::ConfirmDisplayMapper.new(
      confirm_result: result,
      payload: payload,
      scenario: @scenario,
      payment_config: purchase.payment_config
    )
    unless mapper.success?
      message = mapper.error_message.presence || "注文内容を確認できませんでした"
      log_subsc_store_api_call(
        api_action: "confirm_order",
        offer_kind: "base",
        http_method: "PUT",
        path: "/purchase/confirm_order",
        request_body: payload,
        response_body: result,
        success: false,
        error_message: message
      )
      return render json: {
        code: 2,
        success: false,
        message: message,
        errors: result["errors"],
        display: mapper.build
      }, status: :unprocessable_entity
    end

    log_subsc_store_api_call(
      api_action: "confirm_order",
      offer_kind: "base",
      http_method: "PUT",
      path: "/purchase/confirm_order",
      request_body: payload,
      response_body: result,
      success: true
    )
    render json: { code: 1, success: true, display: mapper.build }
  rescue SubscStore::Error => e
    body = e.body.is_a?(Hash) ? e.body : {}
    mapper = SubscStore::ConfirmDisplayMapper.new(
      confirm_result: body,
      payload: defined?(payload) ? payload : {},
      scenario: @scenario,
      payment_config: nil
    )
    message = mapper.error_message.presence || e.message
    log_subsc_store_api_call(
      api_action: "confirm_order",
      offer_kind: "base",
      http_method: "PUT",
      path: "/purchase/confirm_order",
      request_body: defined?(payload) ? payload : {},
      response_body: body.presence || { "message" => e.message },
      success: false,
      http_status: e.status,
      error_message: message
    )
    render json: {
      code: 2,
      success: false,
      message: message,
      display: mapper.build
    }, status: :unprocessable_entity
  rescue StandardError => e
    log_subsc_store_api_call(
      api_action: "confirm_order",
      offer_kind: "base",
      http_method: "PUT",
      path: "/purchase/confirm_order",
      request_body: defined?(payload) ? payload : {},
      response_body: { "message" => e.message },
      success: false,
      error_message: e.message
    )
    render json: { code: 2, success: false, message: e.message }, status: :unprocessable_entity
  end

  def change_order_items
    unless params[:user_id].present?
      return render json: { code: 0, message: "user_id is required" }
    end
    unless @client&.subsc_store?
      return render json: { code: 2, message: "change_order_items is only for subsc_store" }, status: :unprocessable_entity
    end

    order = Order.find_by(scenario_id: @scenario.id, user_input_id: params[:user_id])
    if order.blank? || order.external_order_id.blank?
      return render json: { code: 2, message: "external order id is missing" }, status: :unprocessable_entity
    end
    if order.client_id.present? && @client && order.client_id != @client.id
      return render json: { code: 2, message: "order does not belong to this client" }, status: :forbidden
    end

    quantity = @scenario.scenario_user_responses.find_by(user_input_id: params[:user_id], data_input_name: "quantity")&.value
    credentials = @scenario.subsc_store_api_credentials
    if credentials.blank?
      return render json: { code: 2, message: "サブスクストア API設定をシナリオで選択してください" }, status: :unprocessable_entity
    end
    changer = SubscStore::OrderChange.new(credentials)
    after_item = permitted_change_order_after_item
    offer_kind = params[:offer_kind].presence || SubscStore::OrderChange::OFFER_KIND_UPSELL
    payload = changer.build_payload(
      @scenario,
      quantity: (quantity.presence || 1).to_i,
      after_item: after_item,
      offer_kind: offer_kind
    )
    change_path = "/orders/#{order.external_order_id}/change_order_items"
    result = changer.confirm_and_execute(order.external_order_id, payload)
    log_subsc_store_api_call(
      api_action: "change_order_items",
      offer_kind: offer_kind.to_s,
      http_method: "PUT/POST",
      path: change_path,
      request_body: payload,
      response_body: result,
      success: true
    )
    render json: { code: 1, data: result }
  rescue SubscStore::Error => e
    log_subsc_store_api_call(
      api_action: "change_order_items",
      offer_kind: defined?(offer_kind) ? offer_kind.to_s : "upsell",
      http_method: "PUT/POST",
      path: defined?(change_path) ? change_path : "/orders/change_order_items",
      request_body: defined?(payload) ? payload : {},
      response_body: e.body.presence || { "message" => e.message },
      success: false,
      http_status: e.status,
      error_message: e.message
    )
    render json: { code: 2, message: e.message, body: e.body }, status: :unprocessable_entity
  end

  def payment_config
    credentials = @scenario.subsc_store_api_credentials
    if credentials.blank?
      return render json: { code: 2, message: "サブスクストア API設定をシナリオで選択してください" }, status: :unprocessable_entity
    end

    config = SubscStore::PaymentConfig.new(SubscStore::HttpClient.new(credentials)).public_tokenize_config
    render json: { code: 1, data: config }
  rescue SubscStore::Error => e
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

  REPORT_CONVERSION_DEVICES = %w[pc tablet smartphone].freeze

  def record_report_conversion
    device = params[:device].to_s
    device = "pc" unless REPORT_CONVERSION_DEVICES.include?(device)
    AnalyticScenario.create!(
      type_of_analytic: "#{device}_conversion",
      scenario: @scenario
    )
  rescue StandardError => e
    Rails.logger.warn(
      "Report conversion count failed scenario_id=#{@scenario&.id} user_id=#{params[:user_id]} error=#{e.message}"
    )
  end

  def dispatch_subsc_store_order
    if @scenario.execution_policy_api?
      SubscStoreApiJob.new.perform(params[:scenario_id], params[:user_id], credit_card_params)
      return
    end

    SubscStoreJob.perform_async(params[:scenario_id], params[:user_id])
  end

  def build_subsc_store_purchase
    conversations = @scenario.scenario_user_responses.where(user_input_id: params[:user_id])
    credentials = @scenario.subsc_store_api_credentials
    raise SubscStore::Error, "サブスクストア API設定をシナリオで選択してください" if credentials.blank?

    purchase = SubscStore::Purchase.new(credentials)
    payload = SubscStore::OrderPayloadBuilder.new(
      @scenario,
      conversations,
      credit_card: credit_card_params,
      payment_config: purchase.payment_config
    ).build
    [purchase, payload]
  end

  def credit_card_params
    raw = params[:credit_card] || params[:credit_card_token] || {}
    raw = raw.to_unsafe_h if raw.respond_to?(:to_unsafe_h)
    raw = {} unless raw.is_a?(Hash)
    raw.stringify_keys.slice("token_key", "masked_card_number", "brand", "expire_month", "expire_year", "holder_name")
  end

  def permitted_change_order_after_item
    raw = params[:after_item]
    return nil if raw.blank?

    if raw.respond_to?(:permit)
      return raw.permit(*SubscStore::OrderChange::AFTER_ITEM_KEYS).to_h
    end

    raw = raw.to_unsafe_h if raw.respond_to?(:to_unsafe_h)
    return nil unless raw.is_a?(Hash)

    raw.with_indifferent_access.slice(*SubscStore::OrderChange::AFTER_ITEM_KEYS.map(&:to_s), *SubscStore::OrderChange::AFTER_ITEM_KEYS)
  end

  def set_scenario
    @scenario = Scenario.find_by(id: params[:scenario_id])
    if @scenario.blank?
      render json: { code: 2, message: "not found" }, status: :not_found
      return
    end

    @client = @scenario.chatbot&.user&.client
  end

  def log_subsc_store_api_call(
    api_action:,
    offer_kind:,
    http_method:,
    path:,
    request_body:,
    response_body:,
    success:,
    http_status: nil,
    error_message: nil
  )
    SubscStore::ApiCallLogger.record!(
      client: @client,
      scenario: @scenario,
      user_input_id: params[:user_id],
      api_action: api_action,
      offer_kind: offer_kind,
      http_method: http_method,
      path: path,
      request_body: request_body,
      response_body: response_body,
      success: success,
      http_status: http_status,
      error_message: error_message
    )
  end
end
