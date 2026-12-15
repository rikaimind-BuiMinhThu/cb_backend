module Api
  module V2
    module Orders
      class PaymentConfig
        def self.call(scenario:)
          new(scenario: scenario).call
        end

        def initialize(scenario:)
          @scenario = scenario
        end

        def call
          credentials = @scenario.subsc_store_api_credentials
          if credentials.blank?
            return ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.subsc_store_api_setting_required"))
          end

          config = ::Api::V2::SubscStore::PaymentConfig.new(::Api::V2::SubscStore::HttpClient.new(credentials)).public_tokenize_config
          ::Api::V2::Result.ok(data: config)
        rescue ::Api::V2::SubscStore::Error => e
          Rails.logger.error(
            "[::Api::V2::Orders::PaymentConfig] scenario_id=#{@scenario&.id} error=#{e.class}: #{e.message}"
          )
          ::Api::V2::Result.unprocessable(message: e.message)
        end
      end
    end
  end
end
