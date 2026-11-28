class Api::V1::Managements::SubscStoreApiLogsController < ApplicationController
  skip_before_action :verify_authenticity_token

  def index
    return render json: { code: 2, message: "No permission" } unless allowed_role?

    chatbot = find_authorized_chatbot
    return render json: { code: 2, message: "Chatbot not found" } if chatbot.blank?

    logs = SubscStoreApiLog.for_chatbot(chatbot.id).newest_first
    logs = logs.where(api_action: params[:api_action]) if params[:api_action].present?
    logs = logs.where(offer_kind: params[:offer_kind]) if params[:offer_kind].present?
    logs = logs.where(success: ActiveModel::Type::Boolean.new.cast(params[:success])) if params.key?(:success) && params[:success].present?
    if params[:start_date].present?
      logs = logs.where("DATE(created_at) >= ?", params[:start_date].to_date)
    end
    if params[:end_date].present?
      logs = logs.where("DATE(created_at) <= ?", params[:end_date].to_date)
    end

    total = logs.count
    page_logs = logs.page(params[:page]).per(25)
    scenario_names = Scenario.where(id: page_logs.map(&:scenario_id).uniq).pluck(:id, :name).to_h

    render json: {
      code: 1,
      data: page_logs.map { |row| list_json(row, scenario_names) },
      total: total
    }
  end

  def show
    return render json: { code: 2, message: "No permission" } unless allowed_role?

    chatbot = find_authorized_chatbot
    return render json: { code: 2, message: "Chatbot not found" } if chatbot.blank?

    row = SubscStoreApiLog.for_chatbot(chatbot.id).find_by(id: params[:id])
    return render json: { code: 2, message: "not found" } if row.blank?

    scenario_name = Scenario.where(id: row.scenario_id).pick(:name)
    render json: { code: 1, data: detail_json(row, scenario_name) }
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

  def list_json(row, scenario_names)
    {
      id: row.id,
      created_at: row.created_at,
      api_action: row.api_action,
      offer_kind: row.offer_kind,
      success: row.success,
      used_mock: row.used_mock,
      scenario_id: row.scenario_id,
      scenario_name: scenario_names[row.scenario_id],
      user_input_id: row.user_input_id,
      error_message: row.error_message
    }
  end

  def detail_json(row, scenario_name)
    list_json(row, { row.scenario_id => scenario_name }).merge(
      http_method: row.http_method,
      path: row.path,
      http_status: row.http_status,
      request_body: row.request_json,
      response_body: row.response_json
    )
  end
end
