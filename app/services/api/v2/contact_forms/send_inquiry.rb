module Api
  module V2
    module ContactForms
      class SendInquiry
        EMAIL_REGEX = URI::MailTo::EMAIL_REGEXP

        def self.call(inquiry_params:)
          new(inquiry_params: inquiry_params).call
        end

        def initialize(inquiry_params:)
          @inquiry_params = inquiry_params
        end

        def call
          email_settings = @inquiry_params[:email_settings] || {}
          fields = @inquiry_params[:fields] || {}
          chatbot_id = @inquiry_params[:chatbot_id]

          send_to_user = ActiveModel::Type::Boolean.new.cast(email_settings[:send_to_user])
          send_to_staff = ActiveModel::Type::Boolean.new.cast(email_settings[:send_to_staff])

          return ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.email_settings_are_disabled")) if !send_to_user && !send_to_staff

          email = fields[:email].to_s.strip
          if send_to_user && email.blank?
            return ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.required_fields_are_missing"))
          end

          if email.present? && !EMAIL_REGEX.match?(email)
            return ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.invalid_user_email"))
          end

          if send_to_user
            unless template_belongs_to_chatbot?(email_settings[:user_email_id], chatbot_id)
              return ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.user_email_template_is_required"))
            end
          end

          if send_to_staff
            unless template_belongs_to_chatbot?(email_settings[:staff_email_id], chatbot_id)
              return ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.staff_email_template_is_required"))
            end
          end

          payload = {
            chatbot_id: chatbot_id,
            scenario_id: @inquiry_params[:scenario_id],
            form_template: @inquiry_params[:form_template],
            fields: fields.to_h,
            email_settings: email_settings.to_h
          }

          ContactFormMailJob.perform_async(payload.as_json)
          ::Api::V2::Result.new(body: { message: I18n.t("api.v2.messages.success") }, status: :accepted)
        rescue StandardError => e
          Rails.logger.error(e)
          e.backtrace&.each { |line| Rails.logger.error(line) }
          ::Api::V2::Result.unprocessable(message: e.message)
        end

        private

        def template_belongs_to_chatbot?(email_id, chatbot_id)
          return false if email_id.blank? || chatbot_id.blank?

          Email.exists?(id: email_id, chatbot_id: chatbot_id)
        end
      end
    end
  end
end