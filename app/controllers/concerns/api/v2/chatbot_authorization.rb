module Api
  module V2
    module ChatbotAuthorization
      extend ActiveSupport::Concern

      private

      def allowed_admin_roles?
        current_user&.admin_deel? || current_user&.admin_client?
      end

      def find_chatbot(bot_id = params[:bot_id] || params[:chatbot_id] || params[:id])
        Chatbot.find_by(id: bot_id)
      end

      def find_authorized_chatbot(bot_id = params[:bot_id] || params[:chatbot_id])
        chatbot = find_chatbot(bot_id)
        return nil if chatbot.blank?
        return chatbot if current_user&.admin_deel?
        return chatbot if current_user&.admin_client? && chatbot.user&.client_id == current_user.client_id

        nil
      end

      def authorized_for_ig?(chatbot)
        return true if current_user&.admin_deel?
        return true if current_user&.admin_client? && chatbot.user&.client_id == current_user.client_id

        false
      end
    end
  end
end
