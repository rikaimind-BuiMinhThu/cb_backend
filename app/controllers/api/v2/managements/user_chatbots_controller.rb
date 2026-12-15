class Api::V2::Managements::UserChatbotsController < ApplicationController
  include ::Api::V2::RendersResult

  before_action :check_chatbot, only: [:index, :create]
  before_action :find_user_chatbot, only: [:update, :destroy]
  before_action :check_bot_admin, only: [:create, :update, :destroy]

  def index
    unless current_user.admin_deel? || UserChatbot.find_by(user_id: current_user.id, chatbot_id: params[:chatbot_id]).present?
      return render_result(::Api::V2::Result.forbidden)
    end

    @user_chatbots = @chatbot.user_chatbots
  end

  def create
    user = User.find_by(email: params[:user_chatbot][:email])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_user"))) if user.blank?

    user_chatbot = UserChatbot.new(user: user, chatbot_id: params[:user_chatbot][:chatbot_id], role: params[:user_chatbot][:role])
    return render_result(::Api::V2::Result.ok(data: user_chatbot)) if user_chatbot.save

    render_result(::Api::V2::Result.unprocessable(message: user_chatbot.errors.full_messages[0]))
  end

  def update
    if @user_chatbot.bot_admin? && @user_chatbot.chatbot.user_id == @user_chatbot.user_id
      return render_result(::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.dont_update")))
    end
    return render_result(::Api::V2::Result.ok(data: @user_chatbot)) if @user_chatbot.update(role: params[:user_chatbot][:role])

    render_result(::Api::V2::Result.unprocessable(message: @user_chatbot.errors.full_messages[0]))
  end

  def destroy
    if @user_chatbot.bot_admin? && @user_chatbot.chatbot.user_id == @user_chatbot.user_id
      return render_result(::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.dont_delete")))
    end
    return render_result(::Api::V2::Result.ok(data: @user_chatbot)) if @user_chatbot.destroy

    render_result(::Api::V2::Result.unprocessable(message: @user_chatbot.errors.full_messages[0]))
  end

  private

  def check_chatbot
    @chatbot = Chatbot.find_by(id: params[:chatbot_id]) if params[:chatbot_id].present?
    if params[:user_chatbot].present? && params[:user_chatbot][:chatbot_id].present?
      @chatbot = Chatbot.find_by(id: params[:user_chatbot][:chatbot_id])
    end
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.chatbot_not_found"))) if @chatbot.blank?
  end

  def find_user_chatbot
    @user_chatbot = UserChatbot.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_subuser"))) if @user_chatbot.blank?
  end

  def check_bot_admin
    return if current_user.admin_deel?

    @current_user_chatbot = @user_chatbot.chatbot.user_chatbots.find_by(user_id: current_user.id) if @user_chatbot.present?
    @current_user_chatbot = @chatbot.user_chatbots.find_by(user_id: current_user.id) if @chatbot.present?
    if @current_user_chatbot.blank?
      return render_result(::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.something_went_wrong")))
    end
    return render_result(::Api::V2::Result.forbidden) unless @current_user_chatbot.bot_admin?
  end
end
