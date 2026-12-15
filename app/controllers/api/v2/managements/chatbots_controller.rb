class Api::V2::Managements::ChatbotsController < ApplicationController
  include ::Api::V2::RendersResult

  skip_before_action :permision, only: [:webchat_sdk, :show, :chat_body_version]
  skip_before_action :verify_authenticity_token, only: [:webchat_sdk, :show, :chat_body_version]

  def index
    render_result(
      ::Api::V2::Chatbots::Index.call(
        current_user: current_user,
        name: params[:name],
        status: params[:status],
        page: params[:page]
      )
    )
  end

  def show
    unless UserChatbot.find_by(chatbot_id: params[:id]).present? || current_user.admin_deel?
      return render_result(::Api::V2::Result.forbidden)
    end

    @chatbot = Chatbot.joins({ user_chatbots: :user }).select("chatbots.*, users.full_name as owner_name").find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_chatbot"))) if @chatbot.blank?
  end

  def create
    return render_result(::Api::V2::Result.forbidden) unless current_user.admin_deel? || current_user.admin_client?

    render_result(::Api::V2::Chatbots::Save.create(chatbot_attributes: chatbot_params, current_user: current_user))
  end

  def update
    chatbot = Chatbot.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.chatbot_not_found"))) if chatbot.blank?
    return render_result(::Api::V2::Result.forbidden) unless can_update_chatbot?(chatbot)

    render_result(::Api::V2::Chatbots::Save.update(chatbot: chatbot, chatbot_attributes: chatbot_params))
  end

  def destroy
    chatbot = Chatbot.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.chatbot_not_found"))) if chatbot.blank?
    unless current_user.admin_deel? || current_user.id == chatbot.user_id
      return render_result(::Api::V2::Result.forbidden)
    end

    render_result(::Api::V2::Chatbots::Save.destroy(chatbot: chatbot, chatbot_id: params[:id]))
  end

  def duplicate
    chatbot = Chatbot.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.chatbot_not_found"))) if chatbot.blank?
    unless current_user.admin_deel? || current_user.id == chatbot.user_id
      return render_result(::Api::V2::Result.forbidden)
    end

    render_result(::Api::V2::Chatbots::Duplicate.new(current_user: current_user).call(chatbot: chatbot))
  end

  def scenario_selected
    chatbot = Chatbot.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.chatbot_not_found"))) if chatbot.blank?
    unless current_user.admin_deel? || current_user.id == chatbot.user_id
      return render_result(::Api::V2::Result.forbidden)
    end
    if Scenario.find_by(id: params[:scenario_selected]).blank?
      return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.scenario_not_found")))
    end

    render_result(::Api::V2::Chatbots::Save.select_scenario(chatbot: chatbot, scenario_selected: params[:scenario_selected]))
  end

  def get_list_chatbot_by_client
    return render_result(::Api::V2::Result.forbidden) unless current_user.admin_deel?

    user_ids = User.admin_client.where(client_id: params[:client_id]).pluck(:id)
    chatbots = Chatbot.select(:id, :bot_name).where("user_id in (?)", user_ids)
    render_result(::Api::V2::Result.ok(data: chatbots))
  end

  def get_design_settings
    render_result(::Api::V2::Chatbots::Sdk.new.get_design_settings(chatbot_id: params[:id]))
  end

  def update_design_settings
    render_result(
      ::Api::V2::Chatbots::Sdk.new.update_design_settings(
        chatbot_id: params[:id],
        design_settings: params[:design_settings]
      )
    )
  end

  def chat_body_version
    chatbot = Chatbot.select(:id, :chat_body_version).find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.chatbot_not_found"))) if chatbot.blank?

    render_result(::Api::V2::Result.ok(data: { chat_body_version: chatbot.chat_body_version }))
  end

  def webchat_sdk
    render_result(::Api::V2::Chatbots::Sdk.new.webchat_sdk(chatbot_id: params[:id]))
  end

  private

  def can_update_chatbot?(chatbot)
    return true if current_user.admin_deel?
    return true if current_user.id == chatbot.user_id

    user_chatbot = UserChatbot.find_by(user_id: current_user.id, chatbot_id: chatbot.id)
    user_chatbot.present? && !user_chatbot.reader?
  end

  def chatbot_params
    params.require(:chatbot).permit(
      :title, :subtitle, :design_type, :main_color, :status, :icon, :bot_name, :main_color_other,
      :opening_bot_icon, :closing_bot_icon, :remove_opening_bot_icon, :remove_closing_bot_icon, :chat_body_version
    )
  end
end
