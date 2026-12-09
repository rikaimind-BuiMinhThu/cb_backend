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

          Lexica::ScenarioOrder.sanitize_card_params!(@params) if @client.lexica?
          records = ScenarioUserResponse.build_record(@params)
          records.each(&:save!) if records.present?
          Api::V2::Result.ok(data: records)
        end
      end
    end
  end
end
