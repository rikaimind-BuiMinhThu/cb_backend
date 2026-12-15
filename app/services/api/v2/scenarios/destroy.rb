module Api
  module V2
    module Scenarios
      class Destroy
        def self.call(scenario:)
          new(scenario: scenario).call
        end

        def initialize(scenario:)
          @scenario = scenario
        end

        def call
          ActiveRecord::Base.transaction do
            @scenario.destroy!
          end
          ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success"))
        rescue StandardError => error
          Rails.logger.error(
            "[::Api::V2::Scenarios::Destroy] scenario_id=#{@scenario.id} error=#{error.class}: #{error.message}"
          )
          ::Api::V2::Result.internal_error(message: error.message)
        end
      end
    end
  end
end
