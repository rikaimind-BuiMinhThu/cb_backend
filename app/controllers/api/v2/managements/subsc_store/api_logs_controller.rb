class Api::V2::Managements::SubscStore::ApiLogsController < ApplicationController
  include ::Api::V2::RendersResult

  skip_before_action :verify_authenticity_token

  def index
    return render_result(::Api::V2::Result.forbidden) unless allowed_role?

    chatbot = find_authorized_chatbot
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.chatbot_not_found"))) if chatbot.blank?

    render_result(
      ::Api::V2::SubscStore::ApiLogs::Query.index(
        chatbot: chatbot,
        filters: {
          api_action: params[:api_action],
          offer_kind: params[:offer_kind],
          success: params[:success],
          start_date: params[:start_date],
          end_date: params[:end_date],
          page: params[:page]
        }
      )
    )
  end

  def show
    return render_result(::Api::V2::Result.forbidden) unless allowed_role?

    chatbot = find_authorized_chatbot
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.chatbot_not_found"))) if chatbot.blank?

    render_result(::Api::V2::SubscStore::ApiLogs::Query.show(chatbot: chatbot, id: params[:id]))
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
end
