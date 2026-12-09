module Api
  module V2
    module Scenarios
      class Duplicate
        def initialize(params:)
          @params = params
        end

        def call(scenario_id:)
          scenario = Scenario.find_by(id: scenario_id)
          return Api::V2::Result.new(body: { code: 2, message: "Scenario not found" }, status: :not_found) if scenario.blank?

          scenario_dup = scenario.dup
          if Scenario.find_by(name: scenario.name + " (1)", chatbot_id: @params[:chatbot_id]).present?
            index = 1
            loop do
              index += 1
              temp_message = Scenario.find_by(
                name: scenario.name + " (#{index})",
                chatbot_id: @params[:chatbot_id]
              )
              break if temp_message.blank?
            end
            scenario_dup.name = scenario.name + " (#{index})"
          else
            scenario_dup.name = scenario.name + " (1)"
          end

          ActiveRecord::Base.transaction do
            scenario_dup.save!
          end
          Api::V2::Result.ok({ code: 1, data: scenario })
        rescue StandardError => error
          Rails.logger.debug(error)
          Api::V2::Result.new(body: { code: 2, message: error }, status: 500)
        end
      end
    end
  end
end