module Api
  module V2
    module ScenarioUserResponses
      class CreateRecords
        def self.call(client:, params:)
          new(client: client, params: params).call
        end

        def initialize(client:, params:)
          @client = client
          @params = params
        end

        def call
          return Api::V2::Result.ok(data: []) unless @client && @params[:user_id].present?

          scenario = Scenario.find_by(id: @params[:scenario_id])
          security = ParamSecurity.config_for(scenario)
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
            "[ScenarioUserResponses::CreateRecords] scenario_id=#{@params[:scenario_id]} error=#{error.code}: #{error.message}"
          )
          Api::V2::Result.unprocessable(message: error.message)
        end
      end
    end
  end
end
