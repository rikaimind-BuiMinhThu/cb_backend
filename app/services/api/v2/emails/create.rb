module Api
  module V2
    module Emails
      class Create
        def initialize(email_params:, cc: nil, bcc: nil)
          @email_params = email_params
          @cc = cc
          @bcc = bcc
        end

        def call
          ActiveRecord::Base.transaction do
            email = Email.create!(@email_params)
            Array(@cc).each do |cc|
              EmailCc.create!(email: email, to: cc)
            end if @cc.present?

            Array(@bcc).each do |bcc|
              EmailBcc.create!(email: email, to: bcc)
            end if @bcc.present?
          end
          Api::V2::Result.ok({ code: 1, message: "Success" })
        rescue StandardError => error
          log_error(error)
          Api::V2::Result.ok({ code: 2, message: error })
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