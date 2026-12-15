module Api
  module V2
    module Emails
      class Duplicate
        def self.call(email:, user:)
          new(email: email, user: user).call
        end

        def initialize(email:, user:)
          @email = email
          @user = user
        end

        def call
          ActiveRecord::Base.transaction do
            new_email = @email.dup
            new_email.user = @user
            new_email.save!
            @email.email_ccs.each do |email_cc|
              EmailCc.create!(email: new_email, to: email_cc.to)
            end
            @email.email_bccs.each do |email_bcc|
              EmailBcc.create!(email: new_email, to: email_bcc.to)
            end
          end
          ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success"))
        rescue StandardError => error
          log_error(error)
          ::Api::V2::Result.unprocessable(message: error.to_s)
        end

        private

        def log_error(error)
          Rails.logger.debug(error)
          error.backtrace.each do |line|
            Rails.logger.error(line)
          end
        end
      end
    end
  end
end