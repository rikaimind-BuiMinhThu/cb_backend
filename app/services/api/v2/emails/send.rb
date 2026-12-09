module Api
  module V2
    module Emails
      class Send
        def initialize(email_id:, variables:)
          @email_id = email_id
          @variables = variables
        end

        def call
          email = Email.find_by(id: @email_id)
          return Api::V2::Result.ok({ code: 2, message: "Cannot find email" }) if email.blank?

          client_email = email.chatbot.user&.client&.reply_smtp_credentials
          EmailMailer.send_email(email, client_email, @variables).deliver
          Api::V2::Result.ok({ code: 1, message: "Success" })
        end
      end
    end
  end
end