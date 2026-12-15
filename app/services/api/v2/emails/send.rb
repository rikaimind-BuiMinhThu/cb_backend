module Api
  module V2
    module Emails
      class Send
        def self.call(email_id:, variables:)
          new(email_id: email_id, variables: variables).call
        end

        def initialize(email_id:, variables:)
          @email_id = email_id
          @variables = variables
        end

        def call
          email = Email.find_by(id: @email_id)
          return ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_email")) if email.blank?

          client_email = email.chatbot.user&.client&.reply_smtp_credentials
          EmailMailer.send_email(email, client_email, @variables).deliver
          ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success"))
        end
      end
    end
  end
end