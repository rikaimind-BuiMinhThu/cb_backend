class Api::V2::Managements::ChatbotsController < ApplicationController
  skip_before_action :permision, only: [:webchat_sdk, :show, :chat_body_version]
  skip_before_action :verify_authenticity_token, only: [:webchat_sdk, :show, :chat_body_version]

  def index
    chatbots = if current_user.admin_deel?
      Chatbot.joins(:user)
             .joins("LEFT JOIN clients ON clients.id = users.client_id")
             .select("chatbots.*, users.full_name as owner_name, clients.name as client_name")
    else
      Chatbot.joins(:user, :user_chatbots)
             .joins("LEFT JOIN clients ON clients.id = users.client_id")
             .where(user_chatbots: { user_id: current_user.id })
             .select("chatbots.*, user_chatbots.role as my_authority, users.full_name as owner_name, clients.name as client_name")
    end
    q = {}
    q[:bot_name_cont] = params[:name] if params[:name].present?
    q[:status_eq] = (params[:status] == 'on') ? 1 : 0 if params[:status].present? && (params[:status] == 'on' || params[:status] == 'off')
    chatbots = chatbots.ransack(q).result(distinct: true)
    total = chatbots.length
    chatbots = chatbots.page(params[:page]).per(10)
    unless current_user.admin_deel?
      chatbots.each do |chatbot|
        chatbot.status = chatbot.status == 0 ? 'off' : 'on'
      end
    end
    render json: {code: 1, data: chatbots, total: total}
  end

  def show
    return render json: {code: 2, message: "No permission"} unless UserChatbot.find_by(chatbot_id: params[:id]).present? || current_user.admin_deel?
    @chatbot = Chatbot.joins({user_chatbots: :user}).select("chatbots.*, users.full_name as owner_name")
                     .find_by(id: params[:id])
    return render json: {code: 2, message: "Cannot find chatbot"} if @chatbot.blank?
  end

  def create
    return render json: {code: 2, message: "No permission"} unless current_user.admin_deel? || current_user.admin_client?
    chatbot = Chatbot.new(chatbot_params)
    chatbot.user = current_user
    chatbot.status = :off
    ActiveRecord::Base.transaction do
      chatbot.save!
      UserChatbot.create!(user: current_user, chatbot: chatbot, role: :bot_admin)
    rescue StandardError => error
      log_request_error(error)
      return render json: {code: 2, message: error.message}
    end
    render json: {code: 1, data: chatbot}
  end

  def update
    chatbot = Chatbot.find_by(id: params[:id])
    return render json: {code: 2, message: "Chatbot not found"} if chatbot.blank?
    return render json: {code: 2, message: "No permission"} unless can_update_chatbot?(chatbot)
    ActiveRecord::Base.transaction do
      chatbot.update!(chatbot_params)
    rescue StandardError => error
      log_request_error(error)
      return render json: {code: 2, message: error.message}
    end
    render json: {code: 1, data: chatbot}
  end

  def destroy
    chatbot = Chatbot.find_by(id: params[:id])
    return render json: {code: 2, message: "Chatbot not found"} if chatbot.blank?
    return render json: {code: 2, message: "No permission"} unless current_user.admin_deel? || current_user.id == chatbot.user_id
    ActiveRecord::Base.transaction do
      UserChatbot.where(chatbot_id: params[:id]).destroy_all
      chatbot.destroy!
    rescue StandardError => error
      log_request_error(error)
      return render json: {code: 2, message: error.message}
    end
    render json: {code: 1, message: "Success"}
  end

  def duplicate
    chatbot = Chatbot.find_by(id: params[:id])
    return render json: {code: 2, message: "Chatbot not found"} if chatbot.blank?
    return render json: {code: 2, message: "No permission"} unless current_user.admin_deel? || current_user.id == chatbot.user_id
    render_result Api::V2::Chatbots::Duplicate.new(current_user: current_user).call(chatbot: chatbot)
  end

  def scenario_selected
    chatbot = Chatbot.find_by(id: params[:id])
    return render json: {code: 2, message: "Chatbot not found"} if chatbot.blank?
    return render json: {code: 2, message: "No permission"} unless current_user.admin_deel? || current_user.id == chatbot.user_id
    return render json: {code: 2, message: "Scenario not found"} if Scenario.find_by(id: params[:scenario_selected]).blank?
    ActiveRecord::Base.transaction do
      chatbot.update! scenario_selected: params[:scenario_selected]
    rescue StandardError => error
      log_request_error(error)
      return render json: {code: 2, message: error.message}
    end
    render json: {code: 1, data: chatbot}
  end

  def get_list_chatbot_by_client
    return render json: {code: 2, message: "No permission"} unless current_user.admin_deel?
    user_ids = User.admin_client.where(client_id: params[:client_id]).pluck(:id)
    chatbots = Chatbot.select(:id, :bot_name)
                      .where("user_id in (?)", user_ids)
    render json: {code: 1, data: chatbots}
  end

  def get_design_settings
    render_result Api::V2::Chatbots::Sdk.new.get_design_settings(chatbot_id: params[:id])
  end

  def update_design_settings
    render_result Api::V2::Chatbots::Sdk.new.update_design_settings(
      chatbot_id: params[:id],
      design_settings: params[:design_settings]
    )
  end

  def chat_body_version
    chatbot = Chatbot.select(:id, :chat_body_version).find_by(id: params[:id])
    return render json: { code: 2, message: "Chatbot not found" } if chatbot.blank?

    render json: { code: 1, data: { chat_body_version: chatbot.chat_body_version } }
  end

  def webchat_sdk
    render_result Api::V2::Chatbots::Sdk.new.webchat_sdk(chatbot_id: params[:id])
  end

  private

  def render_result(result)
    return if result.body.nil? && result.status == :ok

    render json: result.body, status: result.status
  end

  def can_update_chatbot?(chatbot)
    return true if current_user.admin_deel?
    return true if current_user.id == chatbot.user_id

    user_chatbot = UserChatbot.find_by(user_id: current_user.id, chatbot_id: chatbot.id)
    user_chatbot.present? && !user_chatbot.reader?
  end

  def chatbot_params
    params.require(:chatbot).permit(:title, :subtitle, :design_type,
      :main_color, :status, :icon, :bot_name, :main_color_other, :opening_bot_icon, :closing_bot_icon,
      :remove_opening_bot_icon, :remove_closing_bot_icon, :chat_body_version)
  end
end