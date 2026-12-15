module Api
  module V2
    module ChatLogs
      class Index
        def self.call(bot_id:, sc_id: nil, date: nil, start_date: nil, end_date: nil)
          new(
            bot_id: bot_id,
            sc_id: sc_id,
            date: date,
            start_date: start_date,
            end_date: end_date
          ).call
        end

        def initialize(bot_id:, sc_id: nil, date: nil, start_date: nil, end_date: nil)
          @bot_id = bot_id
          @sc_id = sc_id
          @date = date
          @start_date = start_date
          @end_date = end_date
        end

        def call
          scenarios = Scenario.where(chatbot_id: @bot_id)
          scenarios = scenarios.where(id: @sc_id) if @sc_id.present?

          scenario_user_responses = ScenarioUserResponse
            .select(:scenario_id, :user_input_id, "MAX(updated_at) as newest")
            .where(scenario_id: scenarios.select(:id))
            .group(:scenario_id, :user_input_id)
            .order("newest DESC")

          if @date.present?
            scenario_user_responses = scenario_user_responses.where(
              "DATE(created_at) = ?", @date.to_date
            )
          end
          if @start_date.present?
            scenario_user_responses = scenario_user_responses.where(
              "DATE(created_at) >= ?", @start_date.to_date
            )
          end
          if @end_date.present?
            scenario_user_responses = scenario_user_responses.where(
              "DATE(created_at) <= ?", @end_date.to_date
            )
          end

          grouped_responses = ::Api::V2::ChatLog.new(scenario_user_responses).get_grouped_response

          ::Api::V2::Result.ok(
            scenarios: scenarios.to_a,
            chats: grouped_responses
          )
        rescue StandardError => e
          Rails.logger.error(
            "::Api::V2::ChatLogs::Index failed bot_id=#{@bot_id} error=#{e.class}: #{e.message}"
          )
          ::Api::V2::Result.unprocessable(message: e.message)
        end
      end
    end
  end
end
