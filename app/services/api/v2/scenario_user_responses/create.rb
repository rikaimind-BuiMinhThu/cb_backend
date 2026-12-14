module Api
  module V2
    module ScenarioUserResponses
      class Create
        def self.call(scenario:, client:, params:)
          new(scenario: scenario, client: client, params: params).call
        end

        def self.selenium_results(scenario:, client:, params:)
          lexica_result(Lexica::ScenarioOrder.status(scenario, client, params))
        end

        def self.token_failure(scenario:, client:, params:)
          lexica_result(Lexica::ScenarioOrder.token_failure(scenario, client, params))
        end

        def self.zeus_config(scenario:, client:)
          lexica_result(Lexica::ScenarioOrder.zeus_config(scenario, client))
        end

        def initialize(scenario:, client:, params:)
          @scenario = scenario
          @client = client
          @params = params
        end

        def call
          return Api::V2::Result.ok(data: []) unless @client && @params[:user_id].present?

          security = ParamSecurity.config_for(@scenario)
          if ParamSecurity.encrypt_mode?(security) && @params[:message].present?
            message = @params[:message]
            message_hash = message.respond_to?(:to_unsafe_h) ? message.to_unsafe_h : message
            decrypted = ParamSecurity.decrypt_tree!(message_hash.deep_dup, security)
            @params[:message] = decrypted.with_indifferent_access
          end

          Lexica::ScenarioOrder.sanitize_card_params!(@params) if @client.lexica?
          records = ScenarioUserResponse.build_record(@params)
          records.each(&:save!) if records.present?
          Api::V2::Result.ok(data: ParamSecurity.outbound_records(records, security))
        rescue ParamSecurity::Error => error
          Rails.logger.error(
            "[ScenarioUserResponses::Create] scenario_id=#{@scenario&.id} error=#{error.code}: #{error.message}"
          )
          Api::V2::Result.unprocessable(message: error.message)
        end

        def self.lexica_result(payload)
          return Api::V2::Result.ok(nil) if payload.nil?
          return Api::V2::Result.ok(payload) unless payload.is_a?(Hash)

          if payload.key?(:json) || payload.key?("json")
            json = payload[:json] || payload["json"]
            status = payload[:status] || payload["status"] || :ok
            body = json.is_a?(Hash) ? json.except(:code, "code") : json
            return Api::V2::Result.new(body: body, status: status)
          end

          status = payload[:status] || payload["status"] || :ok
          body = payload.except(:status, "status", :code, "code")
          Api::V2::Result.new(body: body, status: status)
        end
        private_class_method :lexica_result
      end
    end
  end
end
