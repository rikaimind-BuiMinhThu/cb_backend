module Api
  module V2
    module Orders
      class ChangeItems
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
            return ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.change_order_items_is_only_for_subsc_store"))
          end

          order = Order.find_by(scenario_id: @scenario.id, user_input_id: @params[:user_id])
          if order.blank? || order.external_order_id.blank?
            return ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.external_order_id_is_missing"))
          end
          if order.client_id.present? && @client && order.client_id != @client.id
            return ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.order_does_not_belong_to_this_client"))
          end

          quantity = @scenario.scenario_user_responses.find_by(user_input_id: @params[:user_id], data_input_name: "quantity")&.value
          credentials = @scenario.subsc_store_api_credentials
          if credentials.blank?
            return ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.subsc_store_api_setting_required"))
          end
          changer = ::Api::V2::SubscStore::OrderChange.new(credentials)
          after_item = permitted_change_order_after_item
          offer_kind = @params[:offer_kind].presence || ::Api::V2::SubscStore::OrderChange::OFFER_KIND_UPSELL
          payload = changer.build_payload(
            @scenario,
            quantity: (quantity.presence || 1).to_i,
            after_item: after_item,
            offer_kind: offer_kind
          )
          change_path = "/orders/#{order.external_order_id}/change_order_items"
          result = changer.confirm_and_execute(order.external_order_id, payload)
          log_subsc_store_api_call(
            api_action: "change_order_items",
            offer_kind: offer_kind.to_s,
            http_method: "PUT/POST",
            path: change_path,
            request_body: payload,
            response_body: result,
            success: true
          )
          ::Api::V2::Result.ok(data: result)
        rescue ::Api::V2::SubscStore::Error => e
          log_subsc_store_api_call(
            api_action: "change_order_items",
            offer_kind: defined?(offer_kind) ? offer_kind.to_s : "upsell",
            http_method: "PUT/POST",
            path: defined?(change_path) ? change_path : "/orders/change_order_items",
            request_body: defined?(payload) ? payload : {},
            response_body: e.body.presence || { "message" => e.message },
            success: false,
            http_status: e.status,
            error_message: e.message
          )
          ::Api::V2::Result.unprocessable(message: e.message.to_s, errors: e.body)
        end

        private

        def permitted_change_order_after_item
          raw = @params[:after_item]
          return nil if raw.blank?

          if raw.respond_to?(:permit)
            return raw.permit(*::Api::V2::SubscStore::OrderChange::AFTER_ITEM_KEYS).to_h
          end

          raw = raw.to_unsafe_h if raw.respond_to?(:to_unsafe_h)
          return nil unless raw.is_a?(Hash)

          raw.with_indifferent_access.slice(*::Api::V2::SubscStore::OrderChange::AFTER_ITEM_KEYS.map(&:to_s), *::Api::V2::SubscStore::OrderChange::AFTER_ITEM_KEYS)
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