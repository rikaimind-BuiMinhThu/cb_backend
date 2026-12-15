module Api
  module V2
    module SubscStore
      class RefreshCatalog
        def self.call(configuration:, client_id:)
          new(configuration: configuration, client_id: client_id).call
        end

        def initialize(configuration:, client_id:)
          @configuration = configuration
          @client_id = client_id
        end

        def call
          @configuration.refresh_catalog!
          ::Api::V2::Result.ok(data: catalog_payload)
        rescue ::Api::V2::SubscStore::Error => error
          Rails.logger.error(
            "[::Api::V2::SubscStore::RefreshCatalog] client_id=#{@client_id} config_id=#{@configuration&.id} " \
            "error=#{error.class}: #{error.message}"
          )
          ::Api::V2::Result.unprocessable(message: error.message.presence || I18n.t("api.v2.messages.catalog_refresh_failed"))
        rescue StandardError => error
          Rails.logger.error(
            "[::Api::V2::SubscStore::RefreshCatalog] client_id=#{@client_id} config_id=#{@configuration&.id} " \
            "error=#{error.class}: #{error.message}"
          )
          ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.catalog_refresh_failed"))
        end

        private

        def catalog_payload
          @configuration.cached_catalog.merge(
            "configuration" => {
              "id" => @configuration.id,
              "name" => @configuration.name,
              "shop_url" => @configuration.shop_url
            },
            "catalog_fetched_at" => @configuration.catalog_fetched_at
          )
        end
      end
    end
  end
end
