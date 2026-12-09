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
            return Api::V2::Result.ok({ code: 0, message: "user_id is required" })
          end
          unless @client&.subsc_store?
            return Api::V2::Result.unprocessable({ code: 2, message: "confirm_order is only for subsc_store" })
          end
          unless @scenario.execution_policy_api?
            return Api::V2::Result.unprocessable({ code: 2, message: "confirm_order is only for API mode" })
          end
          unless @scenario.subsc_store_api_ready?
            return Api::V2::Result.unprocessable({ code: 2, message: "サブスクストア API設定をシナリオで選択してください" })
          end

          purchase, payload = build_subsc_store_purchase
          result = purchase.confirm(payload)
          mapper = SubscStore::ConfirmDisplayMapper.new(
            confirm_result: result,
            payload: payload,
            scenario: @scenario,
            payment_config: purchase.payment_config
          )
          unless mapper.success?
            message = mapper.error_message.presence || "注文内容を確認できませんでした"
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
            return Api::V2::Result.unprocessable({
              code: 2,
              success: false,
              message: message,
              errors: result["errors"],
              display: mapper.build
            })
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
          Api::V2::Result.ok({ code: 1, success: true, display: mapper.build })
        rescue SubscStore::Error => e
          body = e.body.is_a?(Hash) ? e.body : {}
          mapper = SubscStore::ConfirmDisplayMapper.new(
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
          Api::V2::Result.unprocessable({
            code: 2,
            success: false,
            message: message,
            display: mapper.build
          })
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
          Api::V2::Result.unprocessable({ code: 2, success: false, message: e.message })
        end

        private

        def build_subsc_store_purchase
          conversations = @scenario.scenario_user_responses.where(user_input_id: @params[:user_id])
          credentials = @scenario.subsc_store_api_credentials
          raise SubscStore::Error, "サブスクストア API設定をシナリオで選択してください" if credentials.blank?

          purchase = SubscStore::Purchase.new(credentials)
          payload = SubscStore::OrderPayloadBuilder.new(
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
          SubscStore::ApiCallLogger.record!(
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