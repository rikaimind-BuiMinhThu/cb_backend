class Api::V2::Managements::PushMessageHistoriesController < ApplicationController
  include ::Api::V2::RendersResult

  def index
    chatbot = find_chatbot
    return if chatbot.blank?

    histories = if params[:sent_time_from] && params[:sent_time_to]
      PushMessageHistory.where(chatbot_id: params[:chatbot_id])
                        .where("sent_time BETWEEN ? AND ?", params[:sent_time_from], params[:sent_time_to])
                        .includes(:push_message)
    else
      PushMessageHistory.where(chatbot_id: params[:chatbot_id]).includes(:push_message)
    end
    total = histories.length
    histories = histories.page(params[:page]) if params[:page] != "all"
    render_result(::Api::V2::Result.ok(data: histories.as_json(include: [:push_message]), total: total))
  end

  private

  def find_chatbot
    unless current_user.admin_deel? || current_user.admin_client?
      render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.not_have_permission")))
      return
    end

    chatbot = Chatbot.find_by(id: params[:chatbot_id] || params[:id])
    if chatbot.blank?
      render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.not_found_chatbot")))
      return
    end

    user_chatbot = chatbot.user_chatbots.find_by(chatbot_id: params[:chatbot_id], user: current_user)
    if current_user.admin_client? && user_chatbot.blank?
      render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.not_have_permission")))
      return
    end

    chatbot
  end
end
