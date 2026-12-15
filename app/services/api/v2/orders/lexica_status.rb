module Api
  module V2
    module Orders
      class LexicaStatus
        def self.call(scenario:, client:, params:, action:)
          payload =
            case action.to_sym
            when :selenium_results
              ::Api::V2::Lexica::ScenarioOrder.status(scenario, client, params)
            when :token_failures
              ::Api::V2::Lexica::ScenarioOrder.token_failure(scenario, client, params)
            when :zeus_config
              ::Api::V2::Lexica::ScenarioOrder.zeus_config(scenario, client)
            else
              return ::Api::V2::Result.bad_request(message: I18n.t("api.v2.messages.unknown_action"))
            end

          # Lexica helpers historically return a renderable hash with :json / :status keys
          if payload.is_a?(Hash) && (payload.key?(:json) || payload.key?("json"))
            body = payload[:json] || payload["json"]
            status = payload[:status] || payload["status"] || :ok
            return ::Api::V2::Result.new(body: body, status: status)
          end

          ::Api::V2::Result.ok(payload)
        end
      end
    end
  end
end
