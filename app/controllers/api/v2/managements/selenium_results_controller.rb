class Api::V2::Managements::SeleniumResultsController < ApplicationController
  include ::Api::V2::RendersResult

  skip_before_action :verify_authenticity_token
  before_action :require_lexica_staff

  def index
    render_result(
      ::Api::V2::SeleniumResults::List.call(
        chatbot_id: requested_chatbot_id,
        client_id: listing_client_id,
        filters: list_params
      )
    )
  end

  def show
    render_result(
      ::Api::V2::SeleniumResults::Show.call(
        chatbot_id: requested_chatbot_id,
        client_id: listing_client_id,
        id: list_params[:id]
      )
    )
  end

  def screenshot
    result = ::Api::V2::SeleniumResults::Screenshot.call(
      chatbot_id: requested_chatbot_id,
      client_id: listing_client_id,
      id: list_params[:id],
      mode: :main
    )
    return render_result(result) unless result.success?

    send_data result.body[:bytes], type: result.body[:content_type], disposition: "inline"
  end

  def step_screenshot
    result = ::Api::V2::SeleniumResults::Screenshot.call(
      chatbot_id: requested_chatbot_id,
      client_id: listing_client_id,
      id: list_params[:id],
      screenshot_path: list_params[:screenshot_path],
      mode: :step
    )
    return render_result(result) unless result.success?

    send_data result.body[:bytes], type: result.body[:content_type], disposition: "inline"
  end

  private

  def require_lexica_staff
    unless current_user&.admin_deel? || current_user&.admin_client?
      render_result(::Api::V2::Result.forbidden)
      return
    end
    return if lexica_client?

    render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.not_lexica")))
  end

  def list_params
    params.permit(:result, :path, :start_date, :end_date, :page, :id, :screenshot_path, :chatbot_id, :bot_id)
  end

  def lexica_client?
    client&.lexica?
  end

  def client
    @client ||= if current_user.admin_deel?
      Chatbot.find_by(id: requested_chatbot_id)&.user&.client || current_user.client
    else
      current_user.client
    end
  end

  def requested_chatbot_id
    list_params[:chatbot_id].presence || list_params[:bot_id].presence
  end

  def listing_client_id
    return client.id if client
    return current_user.client_id if requested_chatbot_id.blank? && current_user.admin_client?

    nil
  end
end
