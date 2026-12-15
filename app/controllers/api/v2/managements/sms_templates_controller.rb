class Api::V2::Managements::SmsTemplatesController < ApplicationController
  include ::Api::V2::RendersResult

  before_action :require_admin
  before_action :find_chatbot

  def index
    if current_user.admin_client? && @chatbot.user_chatbots.pluck(:user_id).exclude?(current_user.id)
      return render_result(::Api::V2::Result.forbidden)
    end

    page = params[:page] || 1
    sms_templates = @chatbot.sms_templates
    total = sms_templates.length
    list = sms_templates.page(page).per(10)
    render_result(::Api::V2::Result.ok(data: list, total: total))
  end

  def create
    render_result(
      ::Api::V2::SmsTemplates::Save.create(chatbot: @chatbot, user: current_user, template_attributes: sms_template_params)
    )
  end

  def show
    template = SmsTemplate.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.scenario_not_found"))) if template.blank?

    render_result(::Api::V2::Result.ok(data: template))
  end

  def update
    template = SmsTemplate.find_by(id: params[:id])
    render_result(::Api::V2::SmsTemplates::Save.update(template: template, template_attributes: sms_template_params))
  end

  def destroy
    template = SmsTemplate.find_by(id: params[:id])
    render_result(::Api::V2::SmsTemplates::Save.destroy(template: template))
  end

  private

  def sms_template_params
    params.require(:sms_template).permit(:name, :content)
  end

  def find_chatbot
    @chatbot = Chatbot.find_by(id: params[:chatbot_id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_chatbot"))) if @chatbot.blank?
  end

  def require_admin
    return if current_user.admin_deel? || current_user.admin_client?

    render_result(::Api::V2::Result.forbidden)
  end
end
