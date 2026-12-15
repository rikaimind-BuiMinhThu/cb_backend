module Api
  module V2
    module Orders
      class Confirm
        def self.call(scenario:, client:, params:)
          new(scenario: scenario, client: client, params: params).call
        end

        def initialize(scenario:, client:, params:)
          @scenario = scenario
          @client = client
          @params = params
        end

        def call
          unless @params[:user_id].present?
            return ::Api::V2::Result.bad_request(message: I18n.t("api.v2.messages.user_id_is_required"))
          end
          unless @client&.subsc_store?
            return ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.confirm_order_is_only_for_subsc_store"))
          end
          unless @scenario.execution_policy_api?
            return ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.confirm_order_is_only_for_api_mode"))
          end
          unless @scenario.subsc_store_api_ready?
            return ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.subsc_store_api_setting_required"))
          end

          purchase, payload = build_subsc_store_purchase
          result = purchase.confirm(payload)
          mapper = ::Api::V2::SubscStore::ConfirmDisplayMapper.new(
            confirm_result: result,
            payload: payload,
            scenario: @scenario,
            payment_config: purchase.payment_config
          )
          unless mapper.success?
            message = mapper.error_message.presence || I18n.t("api.v2.messages.confirm_order_failed")
            log_subsc_store_api_call(
              api_action: "confirm_order",
              offer_kind: "base",
              http_method: "PUT",
              path: "/purchase/confirm_order",
              request_body: payload,
              response_body: result,
              success: false,
              error_message: message
            )
            return ::Api::V2::Result.new(
              body: {
                message: message,
                errors: result["errors"],
                display: mapper.build
              }.compact,
              status: :unprocessable_entity
            )
          end

          log_subsc_store_api_call(
            api_action: "confirm_order",
            offer_kind: "base",
            http_method: "PUT",
            path: "/purchase/confirm_order",
            request_body: payload,
            response_body: result,
            success: true
          )
          ::Api::V2::Result.ok(display: mapper.build)
        rescue ::Api::V2::SubscStore::Error => e
          body = e.body.is_a?(Hash) ? e.body : {}
          mapper = ::Api::V2::SubscStore::ConfirmDisplayMapper.new(
            confirm_result: body,
            payload: defined?(payload) ? payload : {},
            scenario: @scenario,
            payment_config: nil
          )
          message = mapper.error_message.presence || e.message
          log_subsc_store_api_call(
            api_action: "confirm_order",
            offer_kind: "base",
            http_method: "PUT",
            path: "/purchase/confirm_order",
            request_body: defined?(payload) ? payload : {},
            response_body: body.presence || { "message" => e.message },
            success: false,
            http_status: e.status,
            error_message: message
          )
          ::Api::V2::Result.new(
            body: {
              message: message,
              display: mapper.build
            },
            status: :unprocessable_entity
          )
        rescue StandardError => e
          log_subsc_store_api_call(
            api_action: "confirm_order",
            offer_kind: "base",
            http_method: "PUT",
            path: "/purchase/confirm_order",
            request_body: defined?(payload) ? payload : {},
            response_body: { "message" => e.message },
            success: false,
            error_message: e.message
          )
          ::Api::V2::Result.unprocessable(message: e.message)
        end

        private

        def build_subsc_store_purchase
          conversations = @scenario.scenario_user_responses.where(user_input_id: @params[:user_id])
          credentials = @scenario.subsc_store_api_credentials
          raise ::Api::V2::SubscStore::Error, I18n.t("api.v2.messages.subsc_store_api_setting_required") if credentials.blank?

          purchase = ::Api::V2::SubscStore::Purchase.new(credentials)
          payload = ::Api::V2::SubscStore::OrderPayloadBuilder.new(
            @scenario,
            conversations,
            credit_card: credit_card_params,
            payment_config: purchase.payment_config
          ).build
          [purchase, payload]
        end

        def credit_card_params
          raw = @params[:credit_card] || @params[:credit_card_token] || {}
          raw = raw.to_unsafe_h if raw.respond_to?(:to_unsafe_h)
          raw = {} unless raw.is_a?(Hash)
          raw.stringify_keys.slice("token_key", "masked_card_number", "brand", "expire_month", "expire_year", "holder_name")
        end

        def log_subsc_store_api_call(
          api_action:,
          offer_kind:,
          http_method:,
          path:,
          request_body:,
          response_body:,
          success:,
          http_status: nil,
          error_message: nil
        )
          ::Api::V2::SubscStore::ApiCallLogger.record!(
            client: @client,
            scenario: @scenario,
            user_input_id: @params[:user_id],
            api_action: api_action,
            offer_kind: offer_kind,
            http_method: http_method,
            path: path,
            request_body: request_body,
            response_body: response_body,
            success: success,
            http_status: http_status,
            error_message: error_message
          )
        end
      end
    end
  end
end