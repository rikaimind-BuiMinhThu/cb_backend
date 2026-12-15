class Api::V2::Managements::PushMessagesController < ApplicationController
  include ::Api::V2::RendersResult

  def index
    chatbot = find_chatbot
    return if chatbot.blank?

    push_messages = chatbot.push_messages.includes(:push_message_variables)
    total = push_messages.length
    push_messages = push_messages.page(params[:page]) if params[:page] != "all"
    render_result(
      ::Api::V2::Result.ok(
        data: push_messages.as_json(include: [:push_message_variables]),
        total: total
      )
    )
  end

  def create
    chatbot = find_chatbot
    return if chatbot.blank?

    render_result(
      ::Api::V2::PushMessages::Save.create(
        chatbot: chatbot,
        push_message_attributes: push_message_params,
        variables: params.dig(:push_message, :variables)
      )
    )
  end

  def show
    @push_message = find_push_message
    return if @push_message.blank?
  end

  def update
    push_message = find_push_message(true)
    return if push_message.blank?

    render_result(
      ::Api::V2::PushMessages::Save.update(
        push_message: push_message,
        push_message_attributes: push_message_params,
        variables: params.dig(:push_message, :variables)
      )
    )
  end

  def destroy
    push_message = find_push_message(true)
    return if push_message.blank?

    if current_user.admin_client? && push_message.chatbot.user_chatbots.where(role: [:bot_admin, :editor]).pluck(:user_id).exclude?(current_user.id)
      return render_result(::Api::V2::Result.forbidden)
    end

    render_result(::Api::V2::PushMessages::Save.destroy(push_message: push_message))
  end

  def subscribe
    push_message = find_push_message(true)
    return if push_message.blank?

    render_result(::Api::V2::PushMessages::Schedule.new.subscribe(push_message))
  end

  def unsubscribe
    push_message = find_push_message(true)
    return if push_message.blank?

    render_result(::Api::V2::PushMessages::Schedule.new.unsubscribe(push_message))
  end

  private

  def push_message_params
    params.require(:push_message).permit(
      :title, :sending_method, :email_id, :sms_template_id, :started_at, :has_timezone_exclusion,
      :excluded_time_from, :excluded_time_to, :alternate_send_time, :subscribe_status, :last_message_datetime_since
    )
  end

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

  def find_push_message(_editor_permission = false)
    unless current_user.admin_deel? || current_user.admin_client?
      render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.not_have_permission")))
      return
    end

    push_message = PushMessage.find_by(id: params[:id])
    if push_message.blank?
      render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.not_found_push_message")))
      return
    end

    if push_message.chatbot.blank?
      render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.not_found_chatbot")))
      return
    end

    push_message
  end
end
