module Api
  module V2
    module PaymentGateways
      class Destroy
        def self.call(payment:, current_user:)
          new(payment: payment, current_user: current_user).call
        end

        def initialize(payment:, current_user:)
          @payment = payment
          @current_user = current_user
        end

        def call
          ActiveRecord::Base.transaction do
            @payment.destroy!
            @current_user.payment_gateways.charge_gateways.first&.update(is_default: :yes)
          end
          ::Api::V2::Result.ok(data: @payment)
        rescue StandardError => error
          Rails.logger.error(
            "[::Api::V2::PaymentGateways::Destroy] payment_id=#{@payment.id} error=#{error.class}: #{error.message}"
          )
          ::Api::V2::Result.unprocessable(message: error.message)
        end
      end
    end
  end
end
