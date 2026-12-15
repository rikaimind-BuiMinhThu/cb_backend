module Api
  module V2
    module PaymentHistories
      class Create
        def self.call(payment_attributes:)
          new(payment_attributes: payment_attributes).call
        end

        def initialize(payment_attributes:)
          @payment_attributes = payment_attributes
        end

        def call
          return nil if @payment_attributes.blank?

          ActiveRecord::Base.transaction do
            current_date = Date.today
            end_at = DateTime.parse(@payment_attributes[:end_at]).to_date
            if current_date >= end_at
              create_backfill(current_date, end_at)
            else
              PaymentHistory.new(@payment_attributes).save!
            end
          end
          ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success"))
        rescue StandardError => error
          Rails.logger.error(
            "[::Api::V2::PaymentHistories::Create] client_id=#{@payment_attributes[:client_id]} " \
            "error=#{error.class}: #{error.message}"
          )
          ::Api::V2::Result.unprocessable(message: error.to_s)
        end

        private

        def create_backfill(current_date, end_at)
          client = Client.find_by(id: @payment_attributes[:client_id])
          rows = [{
            client_id: @payment_attributes[:client_id],
            start_at: @payment_attributes[:start_at],
            end_at: @payment_attributes[:end_at],
            paid_at: @payment_attributes[:paid_at],
            status: @payment_attributes[:status],
            price: client.plan == 4 ? 0 : client.price
          }]
          finished = false
          until finished
            if current_date <= end_at
              finished = true
              break
            end
            start_at = end_at + 1.day
            end_at = (start_at + 1.month) - 1.day
            price = current_date > end_at ? client.price : 0
            rows.push(
              client_id: @payment_attributes[:client_id],
              start_at: start_at,
              end_at: end_at,
              paid_at: @payment_attributes[:paid_at],
              status: @payment_attributes[:status],
              price: client.plan == 4 ? 0 : price
            )
          end
          rows.each { |attrs| PaymentHistory.new(attrs).save! }
        end
      end
    end
  end
end
