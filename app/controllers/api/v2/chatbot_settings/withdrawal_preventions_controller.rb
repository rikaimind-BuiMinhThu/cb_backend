class Api::V2::ChatbotSettings::WithdrawalPreventionsController < ApplicationController
  include ::Api::V2::RendersResult

  def show
    chatbot = find_chatbot
    return if chatbot.blank?

    render_result(
      ::Api::V2::Result.ok(
        data: {
          withdrawal_prevention_status: chatbot.withdrawal_prevention_status,
          withdrawal_prevention_image_url: chatbot.withdrawal_prevention_image_url,
          withdrawal_prevention_link_url: chatbot.withdrawal_prevention_link_url
        }
      )
    )
  end

  def update
    chatbot = find_chatbot(true)
    return if chatbot.blank?
    return render_result(::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success"))) if chatbot.update(withdrawal_prevention_params)

    render_result(
      ::Api::V2::Result.unprocessable(
        message: chatbot.errors.full_messages.join(", "),
        errors: chatbot.errors.full_messages
      )
    )
  end

  private

  def withdrawal_prevention_params
    params.require(:withdrawal_prevention).permit(
      :withdrawal_prevention_status, :withdrawal_prevention_image_url, :withdrawal_prevention_link_url
    )
  end

  def find_chatbot(editor_permission = false)
    unless current_user.admin_deel? || current_user.admin_client?
      render_result(::Api::V2::Result.forbidden)
      return
    end

    chatbot = Chatbot.find_by(id: params[:id])
    if chatbot.blank?
      render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_chatbot")))
      return
    end

    chatbot_roles = [:bot_admin, :editor]
    chatbot_roles.push(:reader) if editor_permission.blank?
    if current_user.admin_client? && chatbot.user_chatbots.where(role: chatbot_roles).pluck(:user_id).exclude?(current_user.id)
      render_result(::Api::V2::Result.forbidden)
      return
    end

    chatbot
  end
end
