module Api
  module V2
    module SmsTemplates
      class Save
        def self.create(chatbot:, user:, template_attributes:)
          sms_template = nil
          ActiveRecord::Base.transaction do
            sms_template = SmsTemplate.new(template_attributes)
            sms_template.chatbot = chatbot
            sms_template.user = user
            sms_template.save!
          end
          ::Api::V2::Result.ok(data: sms_template)
        rescue StandardError => error
          log_error("create", error, chatbot_id: chatbot.id)
          ::Api::V2::Result.unprocessable(message: error.to_s)
        end

        def self.update(template:, template_attributes:)
          ActiveRecord::Base.transaction do
            template.update!(template_attributes)
          end
          ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success"), data: template)
        rescue StandardError => error
          log_error("update", error, template_id: template&.id)
          ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.cannot_update"))
        end

        def self.destroy(template:)
          ActiveRecord::Base.transaction do
            template.destroy!
          end
          ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success"))
        rescue StandardError => error
          log_error("destroy", error, template_id: template&.id)
          ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.cannot_remove"))
        end

        def self.log_error(action, error, chatbot_id: nil, template_id: nil)
          Rails.logger.error(
            "[::Api::V2::SmsTemplates::Save##{action}] chatbot_id=#{chatbot_id} template_id=#{template_id} " \
            "error=#{error.class}: #{error.message}"
          )
          Array(error.backtrace).each { |line| Rails.logger.error(line) }
        end
      end
    end
  end
end
