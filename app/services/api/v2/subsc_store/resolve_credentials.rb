module Api
  module V2
    module SubscStore
      class ResolveCredentials
        def self.call(params:, client: nil)
          from_params = ::Api::V2::SubscStore::Credentials.new(
            shop_url: params[:shop_url].presence || params.dig(:subsc_store_api_configuration, :shop_url),
            client_id: params[:api_client_id].presence || params.dig(:subsc_store_api_configuration, :api_client_id),
            client_secret: params[:api_client_secret].presence || params.dig(:subsc_store_api_configuration, :api_client_secret)
          )
          return from_params if client.blank?
          return from_params if from_params.complete?

          if params[:id].present? && params[:id].to_s != "test_connection"
            config = client.subsc_store_api_configurations.find_by(id: params[:id])
            return config.as_credentials if config.present?
          end

          from_params
        end
      end
    end
  end
end
