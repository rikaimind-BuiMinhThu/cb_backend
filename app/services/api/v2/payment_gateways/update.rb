module Api
  module V2
    module PaymentGateways
      class Update
        def self.call(payment:, current_user:, payment_attributes:)
          new(payment: payment, current_user: current_user, payment_attributes: payment_attributes).call
        end

        def initialize(payment:, current_user:, payment_attributes:)
          @payment = payment
          @current_user = current_user
          @payment_attributes = payment_attributes
        end

        def call
          ActiveRecord::Base.transaction do
            if @payment_attributes[:is_default] == "yes"
              @current_user.payment_gateways.where.not(id: @payment.id).each do |payment_gateway|
                payment_gateway.update!(is_default: :no)
              end
            end
            @payment.update!(@payment_attributes)
          end
          ::Api::V2::Result.ok(data: @payment)
        rescue StandardError => error
          Rails.logger.error(
            "[::Api::V2::PaymentGateways::Update] payment_id=#{@payment.id} error=#{error.class}: #{error.message}"
          )
          ::Api::V2::Result.unprocessable(message: error.message)
        end
      end
    end
  end
end
