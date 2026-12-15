module Api
  module V2
    module SubscStore
      class TestConnection
        def self.call(credentials:, client_id: nil)
          new(credentials: credentials, client_id: client_id).call
        end

        def initialize(credentials:, client_id:)
          @credentials = credentials
          @client_id = client_id
        end

        def call
          if @credentials.blank? || !@credentials.complete?
            return ::Api::V2::Result.unprocessable(
              message: I18n.t("api.v2.messages.subsc_store_credentials_required")
            )
          end

          token = ::Api::V2::SubscStore::Auth.new(@credentials).access_token
          if token.present?
            ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.connection_succeeded"))
          else
            ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.connection_failed"))
          end
        rescue ::Api::V2::SubscStore::Error => error
          Rails.logger.error(
            "[::Api::V2::SubscStore::TestConnection] client_id=#{@client_id} error=#{error.class}: #{error.message}"
          )
          ::Api::V2::Result.unprocessable(message: error.message.presence || I18n.t("api.v2.messages.connection_failed"))
        rescue StandardError => error
          Rails.logger.error(
            "[::Api::V2::SubscStore::TestConnection] client_id=#{@client_id} error=#{error.class}: #{error.message}"
          )
          ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.connection_failed"))
        end
      end
    end
  end
end
