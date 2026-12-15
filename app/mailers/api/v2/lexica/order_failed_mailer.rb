# frozen_string_literal: true

module Api
  module V2
    module Lexica
      class OrderFailedMailer < ApplicationMailer
        def send_email(email, client_email, data)
          @email = email
          @content = data
          mail(to: email, bcc: client_email, subject: "Order Failed!!!")
        end
      end
    end
  end
end
