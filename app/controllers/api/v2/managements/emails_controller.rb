class Api::V2::Managements::EmailsController < ApplicationController
  include ::Api::V2::RendersResult

  skip_before_action :permision, only: :send_email
  skip_before_action :verify_authenticity_token, only: :send_email

  def index
    return render_result(::Api::V2::Result.forbidden) unless current_user.admin_deel? || current_user.admin_client?

    @chatbot = Chatbot.find_by(id: params[:chatbot_id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_chatbot"))) if @chatbot.blank?
    if current_user.admin_client? && @chatbot.user_chatbots.pluck(:user_id).exclude?(current_user.id)
      return render_result(::Api::V2::Result.forbidden)
    end

    page = params[:page] || 1
    @emails = Email.where(chatbot_id: @chatbot.id).includes(:email_ccs, :email_bccs)
    if current_user.admin_client?
      user_ids = current_user.client.users.pluck(:id)
      @emails = @emails.where(user_id: user_ids)
    end
    @total = @emails.length
    @emails = @emails.page(page) if page != "all"
  end

  def create
    return render_result(::Api::V2::Result.forbidden) unless current_user.admin_deel? || current_user.admin_client?

    chatbot = Chatbot.find_by(id: params[:email][:chatbot_id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_chatbot"))) if chatbot.blank?
    if current_user.admin_client? && chatbot.user_chatbots.where(role: [:bot_admin, :editor]).pluck(:user_id).exclude?(current_user.id)
      return render_result(::Api::V2::Result.forbidden)
    end

    render_result(
      ::Api::V2::Emails::Create.new(
        email_params: email_params,
        cc: params[:email][:cc],
        bcc: params[:email][:bcc]
      ).call
    )
  end

  def show
    return render_result(::Api::V2::Result.forbidden) unless current_user.admin_deel? || current_user.admin_client?

    email = Email.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_email"))) if email.blank?
    if current_user.admin_client? && email.chatbot.user_chatbots.pluck(:user_id).exclude?(current_user.id)
      return render_result(::Api::V2::Result.forbidden)
    end

    render_result(::Api::V2::Result.ok(data: { email: email, email_cc: email.email_ccs, email_bcc: email.email_bccs }))
  end

  def update
    return render_result(::Api::V2::Result.forbidden) unless current_user.admin_deel? || current_user.admin_client?

    email = Email.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_email"))) if email.blank?

    chatbot = Chatbot.find_by(id: params[:email][:chatbot_id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_chatbot"))) if chatbot.blank?
    if current_user.admin_client? && chatbot.user_chatbots.where(role: [:bot_admin, :editor]).pluck(:user_id).exclude?(current_user.id)
      return render_result(::Api::V2::Result.forbidden)
    end

    render_result(
      ::Api::V2::Emails::Update.call(
        email: email,
        email_params: email_params,
        cc: params[:email][:cc],
        bcc: params[:email][:bcc]
      )
    )
  end

  def destroy
    return render_result(::Api::V2::Result.forbidden) unless current_user.admin_deel? || current_user.admin_client?

    email = Email.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_email"))) if email.blank?
    if current_user.admin_client? && email.chatbot.user_chatbots.where(role: [:bot_admin, :editor]).pluck(:user_id).exclude?(current_user.id)
      return render_result(::Api::V2::Result.forbidden)
    end

    render_result(::Api::V2::Emails::Destroy.call(email: email))
  end

  def duplicate
    return render_result(::Api::V2::Result.forbidden) unless current_user.admin_deel? || current_user.admin_client?

    email = Email.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_email"))) if email.blank?
    if current_user.admin_client? && email.chatbot.user_chatbots.where(role: [:bot_admin, :editor]).pluck(:user_id).exclude?(current_user.id)
      return render_result(::Api::V2::Result.forbidden)
    end

    render_result(::Api::V2::Emails::Duplicate.new(email: email, user: current_user).call)
  end

  def get_list_emails_by_chatbot
    return render_result(::Api::V2::Result.forbidden) unless current_user.admin_deel? || current_user.admin_client?

    chatbot = Chatbot.find_by(id: params[:chatbot_id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_chatbot"))) if chatbot.blank?
    if current_user.admin_client? && chatbot.user_chatbots.pluck(:user_id).exclude?(current_user.id)
      return render_result(::Api::V2::Result.forbidden)
    end

    emails = Email.select(:id, :email_template_name).where(chatbot_id: chatbot.id)
    render_result(::Api::V2::Result.ok(data: emails))
  end

  def send_email
    render_result(::Api::V2::Emails::Send.new(email_id: params[:id], variables: params[:variables]).call)
  end

  private

  def email_params
    params.require(:email).merge!(user_id: current_user.id).permit(
      :email_template_name, :sender_name, :to, :reply_to, :subject, :content, :user_id, :chatbot_id
    )
  end
end
