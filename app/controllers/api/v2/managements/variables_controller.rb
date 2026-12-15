class Api::V2::Managements::VariablesController < ApplicationController
  include ::Api::V2::RendersResult

  before_action :check_chatbot_present

  def index
    variables = Variable.where(chatbot_id: params[:chatbot_id])
    variables = variables.ransack(variable_name_cont: params[:name]).result if params[:name].present?
    total = variables.length
    variables = variables.page(params[:page]) if params[:page] != "all"
    render_result(::Api::V2::Result.ok(data: variables, total: total))
  end

  def show
    variable = Variable.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.variable_not_found"))) if variable.blank?

    render_result(::Api::V2::Result.ok(data: variable))
  end

  def create
    render_result(::Api::V2::Variables::Save.create(chatbot_id: params[:chatbot_id], variable_attributes: variable_params))
  end

  def update
    variable = Variable.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.variable_not_found"))) if variable.blank?

    render_result(::Api::V2::Variables::Save.update(variable: variable, variable_attributes: variable_params))
  end

  def destroy
    variable = Variable.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.variable_not_found"))) if variable.blank?

    render_result(::Api::V2::Variables::Save.destroy(variable: variable))
  end

  private

  def variable_params
    params.require(:variable).permit(:variable_name, :default_value)
  end

  def check_chatbot_present
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.chatbot_not_found"))) if Chatbot.find_by(id: params[:chatbot_id]).blank?
    return if current_user.admin_deel?

    user_chatbot = UserChatbot.find_by(user_id: current_user.id, chatbot_id: params[:chatbot_id])
    return render_result(::Api::V2::Result.forbidden) if user_chatbot.blank? || user_chatbot.reader?
  end
end
