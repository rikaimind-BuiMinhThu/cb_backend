module Api
  module V2
    module Emails
      class Destroy
        def self.call(email:)
          new(email: email).call
        end

        def initialize(email:)
          @email = email
        end

        def call
          ActiveRecord::Base.transaction do
            @email.email_ccs.each(&:destroy!)
            @email.email_bccs.each(&:destroy!)
            @email.destroy!
          end
          ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success"))
        rescue StandardError => error
          Rails.logger.error("[::Api::V2::Emails::Destroy] email_id=#{@email.id} error=#{error.class}: #{error.message}")
          Array(error.backtrace).each { |line| Rails.logger.error(line) }
          ::Api::V2::Result.unprocessable(message: error.to_s)
        end
      end
    end
  end
end
