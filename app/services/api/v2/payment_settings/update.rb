module Api
  module V2
    module PaymentSettings
      class Update
        def self.specify_gateway(chatbot:, gateway_attributes:, variables:)
          new(chatbot: chatbot).specify_gateway(gateway_attributes: gateway_attributes, variables: variables)
        end

        def self.settlement_fee(chatbot:, fee_attributes:, variables:)
          new(chatbot: chatbot).settlement_fee(fee_attributes: fee_attributes, variables: variables)
        end

        def self.shipping_fee(chatbot:, fee_attributes:, variables:)
          new(chatbot: chatbot).shipping_fee(fee_attributes: fee_attributes, variables: variables)
        end

        def self.np_deferred(chatbot:, payment_attributes:)
          new(chatbot: chatbot).np_deferred(payment_attributes: payment_attributes)
        end

        def initialize(chatbot:)
          @chatbot = chatbot
        end

        def specify_gateway(gateway_attributes:, variables:)
          ActiveRecord::Base.transaction do
            @chatbot.specify_payment_variables.each(&:destroy!)
            @chatbot.update!(gateway_attributes)
            variables.each do |variable|
              specify_payment = SpecifyPaymentVariable.new(variable_attributes(variable, :variable_value, :payment_gateway_id))
              specify_payment.chatbot = @chatbot
              specify_payment.save!
            end
          end
          ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success_3"))
        rescue StandardError => error
          log_error("specify_gateway", error)
          ::Api::V2::Result.unprocessable(message: error.to_s)
        end

        def settlement_fee(fee_attributes:, variables:)
          ActiveRecord::Base.transaction do
            @chatbot.settlement_fee_variables.each(&:destroy!)
            @chatbot.update!(fee_attributes)
            variables.each do |variable|
              settlement_fee = SettlementFeeVariable.new(variable_attributes(variable, :variable_value, :commission))
              settlement_fee.chatbot = @chatbot
              settlement_fee.save!
            end
          end
          ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success_3"))
        rescue StandardError => error
          log_error("settlement_fee", error)
          ::Api::V2::Result.unprocessable(message: error.to_s)
        end

        def shipping_fee(fee_attributes:, variables:)
          ActiveRecord::Base.transaction do
            @chatbot.shipping_fee_variables.each(&:destroy!)
            @chatbot.update!(fee_attributes)
            variables.each do |variable|
              shipping_fee = ShippingFeeVariable.new(variable_attributes(variable, :prefecture_id, :amount))
              shipping_fee.chatbot = @chatbot
              shipping_fee.save!
            end
          end
          ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success_3"))
        rescue StandardError => error
          log_error("shipping_fee", error)
          ::Api::V2::Result.unprocessable(message: error.to_s)
        end

        def np_deferred(payment_attributes:)
          ActiveRecord::Base.transaction do
            @chatbot.np_value_settlements.each(&:destroy!)
            @chatbot.update!(payment_attributes)
          end
          ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success"))
        rescue StandardError => error
          log_error("np_deferred", error)
          ::Api::V2::Result.unprocessable(message: error.to_s)
        end

        private

        def variable_attributes(variable, *keys)
          variable.permit(*keys)
        end

        def log_error(action, error)
          Rails.logger.error(
            "[::Api::V2::PaymentSettings::Update##{action}] chatbot_id=#{@chatbot.id} error=#{error.class}: #{error.message}"
          )
          Array(error.backtrace).each { |line| Rails.logger.error(line) }
        end
      end
    end
  end
end
