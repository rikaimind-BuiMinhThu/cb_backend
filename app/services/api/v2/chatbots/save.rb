module Api
  module V2
    module Chatbots
      class Save
        def self.call(action:, current_user:, params:, chatbot_params: nil)
          new(current_user: current_user, params: params, chatbot_params: chatbot_params).public_send(action)
        end

        def initialize(current_user:, params:, chatbot_params: nil)
          @current_user = current_user
          @params = params
          @chatbot_params = chatbot_params
        end

        def index
          chatbots = if @current_user.admin_deel?
            Chatbot.joins(:user)
                   .joins("LEFT JOIN clients ON clients.id = users.client_id")
                   .select("chatbots.*, users.full_name as owner_name, clients.name as client_name")
          else
            Chatbot.joins(:user, :user_chatbots)
                   .joins("LEFT JOIN clients ON clients.id = users.client_id")
                   .where(user_chatbots: { user_id: @current_user.id })
                   .select("chatbots.*, user_chatbots.role as my_authority, users.full_name as owner_name, clients.name as client_name")
          end
          q = {}
          q[:bot_name_cont] = @params[:name] if @params[:name].present?
          if @params[:status].present? && (@params[:status] == "on" || @params[:status] == "off")
            q[:status_eq] = (@params[:status] == "on") ? 1 : 0
          end
          chatbots = chatbots.ransack(q).result(distinct: true)
          total = chatbots.length
          chatbots = chatbots.page(@params[:page]).per(10)
          unless @current_user.admin_deel?
            chatbots.each do |chatbot|
              chatbot.status = chatbot.status == 0 ? "off" : "on"
            end
          end
          ::Api::V2::Result.ok(data: chatbots, total: total)
        end

        def show
          unless UserChatbot.find_by(chatbot_id: @params[:id]).present? || @current_user.admin_deel?
            return ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.no_permission"))
          end

          chatbot = Chatbot.joins(user_chatbots: :user)
                           .select("chatbots.*, users.full_name as owner_name")
                           .find_by(id: @params[:id])
          return ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_chatbot")) if chatbot.blank?

          data = chatbot.as_json.merge(
            "owner_name" => chatbot.try(:owner_name),
            "client_cart_system" => chatbot.user&.client&.cart_system
          )
          ::Api::V2::Result.ok(data: data)
        end

        def create
          return ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.no_permission")) unless admin_role?

          chatbot = Chatbot.new(@chatbot_params)
          chatbot.user = @current_user
          chatbot.status = :off
          ActiveRecord::Base.transaction do
            chatbot.save!
            UserChatbot.create!(user: @current_user, chatbot: chatbot, role: :bot_admin)
          end
          ::Api::V2::Result.ok(data: chatbot)
        rescue StandardError => error
          log_error("create", error)
          ::Api::V2::Result.unprocessable(message: error.message)
        end

        def update
          chatbot = Chatbot.find_by(id: @params[:id])
          return ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.chatbot_not_found")) if chatbot.blank?
          return ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.no_permission")) unless can_update?(chatbot)

          ActiveRecord::Base.transaction do
            chatbot.update!(@chatbot_params)
          end
          ::Api::V2::Result.ok(data: chatbot)
        rescue StandardError => error
          log_error("update", error)
          ::Api::V2::Result.unprocessable(message: error.message)
        end

        def destroy
          chatbot = Chatbot.find_by(id: @params[:id])
          return ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.chatbot_not_found")) if chatbot.blank?
          unless @current_user.admin_deel? || @current_user.id == chatbot.user_id
            return ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.no_permission"))
          end

          ActiveRecord::Base.transaction do
            UserChatbot.where(chatbot_id: @params[:id]).destroy_all
            chatbot.destroy!
          end
          ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success"))
        rescue StandardError => error
          log_error("destroy", error)
          ::Api::V2::Result.unprocessable(message: error.message)
        end

        def scenario_selected
          chatbot = Chatbot.find_by(id: @params[:id])
          return ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.chatbot_not_found")) if chatbot.blank?
          unless @current_user.admin_deel? || @current_user.id == chatbot.user_id
            return ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.no_permission"))
          end
          if Scenario.find_by(id: @params[:scenario_selected]).blank?
            return ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.scenario_not_found"))
          end

          ActiveRecord::Base.transaction do
            chatbot.update!(scenario_selected: @params[:scenario_selected])
          end
          ::Api::V2::Result.ok(data: chatbot)
        rescue StandardError => error
          log_error("scenario_selected", error)
          ::Api::V2::Result.unprocessable(message: error.message)
        end

        def list_by_client
          return ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.no_permission")) unless @current_user.admin_deel?

          user_ids = User.admin_client.where(client_id: @params[:client_id]).pluck(:id)
          chatbots = Chatbot.select(:id, :bot_name).where(user_id: user_ids)
          ::Api::V2::Result.ok(data: chatbots)
        end

        def chat_body_version
          chatbot = Chatbot.select(:id, :chat_body_version).find_by(id: @params[:id])
          return ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.chatbot_not_found")) if chatbot.blank?

          ::Api::V2::Result.ok(data: { chat_body_version: chatbot.chat_body_version })
        end

        private

        def admin_role?
          @current_user.admin_deel? || @current_user.admin_client?
        end

        def can_update?(chatbot)
          return true if @current_user.admin_deel?
          return true if @current_user.id == chatbot.user_id

          user_chatbot = UserChatbot.find_by(user_id: @current_user.id, chatbot_id: chatbot.id)
          user_chatbot.present? && !user_chatbot.reader?
        end

        def log_error(action_name, error)
          Rails.logger.error("[::Api::V2::Chatbots::Save##{action_name}] #{error.class}: #{error.message}")
        end
      end
    end
  end
end
