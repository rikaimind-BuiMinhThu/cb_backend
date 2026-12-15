module Api
  module V2
    module SubscStore
      class SaveConfiguration
        def self.call(action:, current_user:, params:)
          new(current_user: current_user, params: params).public_send(action)
        end

        def initialize(current_user:, params:)
          @current_user = current_user
          @params = params
          @client = nil
          @configuration = nil
        end

        def test_connection
          client, error = load_client
          return error if error
          return ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.not_have_permission")) unless permitted_for_client?(client)

          run_connection_test(resolve_credentials_for_client(client))
        end

        def test_connection_payload
          return ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.not_have_permission")) unless permitted_for_payload_test?

          run_connection_test(resolve_credentials_from_params)
        end

        def catalog
          configuration, error = load_configuration
          return error if error

          catalog_payload(configuration)
        end

        def refresh_catalog
          configuration, error = load_configuration
          return error if error

          configuration.refresh_catalog!
          catalog_payload(configuration)
        rescue ::Api::V2::SubscStore::Error => e
          log_error("refresh_catalog", e)
          ::Api::V2::Result.unprocessable(message: e.message.presence || I18n.t("api.v2.messages.catalog_refresh_failed"))
        rescue StandardError => e
          log_error("refresh_catalog", e)
          ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.catalog_refresh_failed"))
        end

        def usage
          configuration, error = load_configuration
          return error if error

          ::Api::V2::Result.ok(data: configuration.usage_summary)
        end

        private

        def load_client
          client = Client.find_by(id: @params[:client_id])
          return [nil, ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.not_found"))] if client.blank?

          @client = client
          [client, nil]
        end

        def load_configuration
          client, error = load_client
          return [nil, error] if error
          return [nil, ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.not_have_permission"))] unless permitted_for_client?(client)

          configuration = client.subsc_store_api_configurations.find_by(id: @params[:id])
          return [nil, ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.not_found"))] if configuration.blank?

          @configuration = configuration
          [configuration, nil]
        end

        def catalog_payload(configuration)
          ::Api::V2::Result.ok(
            data: configuration.cached_catalog.merge(
              "configuration" => {
                "id" => configuration.id,
                "name" => configuration.name,
                "shop_url" => configuration.shop_url
              },
              "catalog_fetched_at" => configuration.catalog_fetched_at
            )
          )
        end

        def run_connection_test(credentials)
          if credentials.blank? || !credentials.complete?
            return ::Api::V2::Result.unprocessable(
              message: I18n.t("api.v2.messages.subsc_store_credentials_required")
            )
          end

          token = ::Api::V2::SubscStore::Auth.new(credentials).access_token
          if token.present?
            ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.connection_succeeded"))
          else
            ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.connection_failed"))
          end
        rescue ::Api::V2::SubscStore::Error => e
          log_error("test_connection", e)
          ::Api::V2::Result.unprocessable(message: e.message.presence || I18n.t("api.v2.messages.connection_failed"))
        rescue StandardError => e
          log_error("test_connection", e)
          ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.connection_failed"))
        end

        def permitted_for_client?(client)
          return false if client.blank?
          return true if @current_user.admin_deel?

          @current_user.admin_client? && client.id == @current_user.client_id
        end

        def permitted_for_payload_test?
          @current_user.admin_deel? || @current_user.admin_client?
        end

        def resolve_credentials_for_client(client)
          from_params = resolve_credentials_from_params
          return from_params if from_params.complete?

          if @params[:id].present? && @params[:id].to_s != "test_connection"
            config = client.subsc_store_api_configurations.find_by(id: @params[:id])
            return config&.as_credentials if config.present?
          end

          from_params
        end

        def resolve_credentials_from_params
          ::Api::V2::SubscStore::Credentials.new(
            shop_url: @params[:shop_url].presence || @params.dig(:subsc_store_api_configuration, :shop_url),
            client_id: @params[:api_client_id].presence || @params.dig(:subsc_store_api_configuration, :api_client_id),
            client_secret: @params[:api_client_secret].presence || @params.dig(:subsc_store_api_configuration, :api_client_secret)
          )
        end

        def log_error(action_name, error)
          Rails.logger.error(
            "[::Api::V2::SubscStore::SaveConfiguration##{action_name}] client_id=#{@client&.id} " \
            "config_id=#{@configuration&.id} error=#{error.class}: #{error.message}"
          )
        end
      end
    end
  end
end
