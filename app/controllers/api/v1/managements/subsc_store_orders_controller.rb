class Api::V1::Managements::SubscStoreOrdersController < ApplicationController
  skip_before_action :verify_authenticity_token

  def index
    return render json: { code: 2, message: "No permission" } unless allowed_role?

    chatbot = find_authorized_chatbot
    return render json: { code: 2, message: "Chatbot not found" } if chatbot.blank?

    scenario_ids = Scenario.where(chatbot_id: chatbot.id).pluck(:id)
    orders = Order.where(scenario_id: scenario_ids).order(created_at: :desc)
    if params[:start_date].present?
      orders = orders.where("DATE(created_at) >= ?", params[:start_date].to_date)
    end
    if params[:end_date].present?
      orders = orders.where("DATE(created_at) <= ?", params[:end_date].to_date)
    end

    logs_by_key = logs_grouped_for(chatbot.id, orders)
    filtered = orders.select { |order| match_filters?(order, logs_by_key[order_key(order)]) }
    total = filtered.size
    page = [params[:page].to_i, 1].max
    page_orders = filtered.slice((page - 1) * 25, 25) || []
    scenario_names = Scenario.where(id: page_orders.map(&:scenario_id).uniq).pluck(:id, :name).to_h

    render json: {
      code: 1,
      data: page_orders.map { |order| list_json(order, scenario_names, logs_by_key[order_key(order)]) },
      total: total
    }
  end

  def show
    return render json: { code: 2, message: "No permission" } unless allowed_role?

    chatbot = find_authorized_chatbot
    return render json: { code: 2, message: "Chatbot not found" } if chatbot.blank?

    scenario_ids = Scenario.where(chatbot_id: chatbot.id).pluck(:id)
    order = Order.where(scenario_id: scenario_ids).find_by(id: params[:id])
    return render json: { code: 2, message: "not found" } if order.blank?

    logs = SubscStoreApiLog.for_chatbot(chatbot.id)
      .where(scenario_id: order.scenario_id, user_input_id: order.user_input_id)
      .order(created_at: :asc)
    scenario_name = Scenario.where(id: order.scenario_id).pick(:name)

    render json: {
      code: 1,
      data: detail_json(order, scenario_name, logs)
    }
  end

  private

  def allowed_role?
    current_user&.admin_deel? || current_user&.admin_client?
  end

  def requested_chatbot_id
    params[:chatbot_id].presence || params[:bot_id].presence
  end

  def find_authorized_chatbot
    chatbot_id = requested_chatbot_id
    return nil if chatbot_id.blank?

    chatbot = Chatbot.find_by(id: chatbot_id)
    return nil if chatbot.blank?
    return chatbot if current_user.admin_deel?
    return chatbot if chatbot.user&.client_id == current_user.client_id

    nil
  end

  def order_key(order)
    [order.scenario_id, order.user_input_id]
  end

  def logs_grouped_for(chatbot_id, orders)
    keys = orders.map { |order| order_key(order) }.uniq
    return {} if keys.empty?

    scenario_ids = keys.map(&:first).uniq
    user_ids = keys.map(&:last).uniq
    SubscStoreApiLog.for_chatbot(chatbot_id)
      .where(scenario_id: scenario_ids, user_input_id: user_ids)
      .order(created_at: :asc)
      .group_by { |log| [log.scenario_id, log.user_input_id] }
  end

  def match_filters?(order, logs)
    logs ||= []
    if params.key?(:success) && params[:success].present?
      wanted = ActiveModel::Type::Boolean.new.cast(params[:success])
      return false unless order_success(order, logs) == wanted
    end
    if params[:offer_kind].present?
      return false unless logs.any? { |log| log.offer_kind == params[:offer_kind] }
    end
    true
  end

  def order_success(order, logs)
    create_log = logs.reverse.find { |log| log.api_action == "create_order" }
    return create_log.success if create_log
    return true if order.external_order_id.present?

    nil
  end

  def used_mock?(logs)
    logs.any?(&:used_mock)
  end

  def offer_kinds(logs)
    logs.map(&:offer_kind).uniq
  end

  def list_json(order, scenario_names, logs)
    logs ||= []
    {
      id: order.id,
      created_at: order.created_at,
      updated_at: order.updated_at,
      scenario_id: order.scenario_id,
      scenario_name: scenario_names[order.scenario_id],
      user_input_id: order.user_input_id,
      external_order_id: order.external_order_id,
      external_order_uid: order.external_order_uid,
      success: order_success(order, logs),
      used_mock: used_mock?(logs),
      offer_kinds: offer_kinds(logs)
    }
  end

  def detail_json(order, scenario_name, logs)
    list_json(order, { order.scenario_id => scenario_name }, logs).merge(
      api_logs: logs.map { |log| api_log_json(log) }
    )
  end

  def api_log_json(log)
    {
      id: log.id,
      created_at: log.created_at,
      api_action: log.api_action,
      offer_kind: log.offer_kind,
      success: log.success,
      used_mock: log.used_mock,
      http_method: log.http_method,
      path: log.path,
      http_status: log.http_status,
      error_message: log.error_message,
      request_body: log.request_json,
      response_body: log.response_json
    }
  end
end
