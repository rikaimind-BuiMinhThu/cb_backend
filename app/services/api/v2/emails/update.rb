module Api
  module V2
    module Emails
      class Update
        def self.call(action:, current_user:, params:, email_params: nil)
          new(current_user: current_user, params: params, email_params: email_params).public_send(action)
        end

        def initialize(current_user:, params:, email_params: nil)
          @current_user = current_user
          @params = params
          @email_params = email_params
        end

        def index
          return ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.no_permission")) unless admin_role?

          chatbot = Chatbot.find_by(id: @params[:chatbot_id])
          return ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_chatbot")) if chatbot.blank?
          if @current_user.admin_client? && chatbot.user_chatbots.pluck(:user_id).exclude?(@current_user.id)
            return ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.no_permission"))
          end

          page = @params[:page] || 1
          emails = Email.where(chatbot_id: chatbot.id).includes(:email_ccs, :email_bccs)
          if @current_user.admin_client?
            user_ids = @current_user.client.users.pluck(:id)
            emails = emails.where(user_id: user_ids)
          end
          total = emails.length
          emails = emails.page(page) if page != "all"
          ::Api::V2::Result.ok(
            data: emails.map { |email| serialize_email(email) },
            total: total,
            client_email: chatbot.user&.client&.client_email&.email
          )
        end

        def show
          return ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.no_permission")) unless admin_role?

          email = Email.find_by(id: @params[:id])
          return ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_email")) if email.blank?
          if @current_user.admin_client? && email.chatbot.user_chatbots.pluck(:user_id).exclude?(@current_user.id)
            return ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.no_permission"))
          end

          ::Api::V2::Result.ok(
            data: { email: email, email_cc: email.email_ccs, email_bcc: email.email_bccs }
          )
        end

        def update
          return ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.no_permission")) unless admin_role?

          email = Email.find_by(id: @params[:id])
          return ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_email")) if email.blank?

          chatbot = Chatbot.find_by(id: @params[:email][:chatbot_id])
          return ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_chatbot")) if chatbot.blank?
          unless editor_of?(chatbot)
            return ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.no_permission"))
          end

          ActiveRecord::Base.transaction do
            email.update!(@email_params)
            email.email_ccs.each(&:destroy!)
            email.email_bccs.each(&:destroy!)
            create_copies(email)
          end
          ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success"))
        rescue StandardError => error
          log_error("update", error)
          ::Api::V2::Result.unprocessable(message: error.to_s)
        end

        def destroy
          return ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.no_permission")) unless admin_role?

          email = Email.find_by(id: @params[:id])
          return ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_email")) if email.blank?
          unless editor_of?(email.chatbot)
            return ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.no_permission"))
          end

          ActiveRecord::Base.transaction do
            email.email_ccs.each(&:destroy!)
            email.email_bccs.each(&:destroy!)
            email.destroy!
          end
          ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success"))
        rescue StandardError => error
          log_error("destroy", error)
          ::Api::V2::Result.unprocessable(message: error.to_s)
        end

        def list_by_chatbot
          return ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.no_permission")) unless admin_role?

          chatbot = Chatbot.find_by(id: @params[:chatbot_id])
          return ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_chatbot")) if chatbot.blank?
          if @current_user.admin_client? && chatbot.user_chatbots.pluck(:user_id).exclude?(@current_user.id)
            return ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.no_permission"))
          end

          emails = Email.select(:id, :email_template_name).where(chatbot_id: chatbot.id)
          ::Api::V2::Result.ok(data: emails)
        end

        private

        def admin_role?
          @current_user.admin_deel? || @current_user.admin_client?
        end

        def editor_of?(chatbot)
          return true unless @current_user.admin_client?

          chatbot.user_chatbots.where(role: [:bot_admin, :editor]).pluck(:user_id).include?(@current_user.id)
        end

        def create_copies(email)
          if @params[:email][:cc].present?
            @params[:email][:cc].each do |cc|
              EmailCc.create!(email: email, to: cc)
            end
          end
          if @params[:email][:bcc].present?
            @params[:email][:bcc].each do |bcc|
              EmailBcc.create!(email: email, to: bcc)
            end
          end
        end

        def serialize_email(email)
          email.as_json.merge(
            "cc" => email.email_ccs.as_json,
            "bcc" => email.email_bccs.as_json
          )
        end

        def log_error(action_name, error)
          Rails.logger.error("[::Api::V2::Emails::Update##{action_name}] #{error.class}: #{error.message}")
          Array(error.backtrace).each { |line| Rails.logger.error(line) }
        end
      end
    end
  end
end
