module Api
  module V2
    module ScenarioUsers
      class RecordConversion
        def self.call(scenario_id:, bot_type:, user_input_id:)
          new(scenario_id: scenario_id, bot_type: bot_type, user_input_id: user_input_id).call
        end

        def initialize(scenario_id:, bot_type:, user_input_id:)
          @scenario_id = scenario_id
          @bot_type = bot_type
          @user_input_id = user_input_id
        end

        def call
          scenario = Scenario.find_by(id: @scenario_id)
          unless scenario&.chatbot&.user&.client_id
            raise ActiveRecord::RecordNotFound, I18n.t("api.v2.messages.invalid_scenario_id")
          end

          Order.create!(
            scenario_id: @scenario_id,
            bot_type: @bot_type,
            user_input_id: @user_input_id,
            client_id: scenario.chatbot.user.client_id
          )
          ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.order_created_successfully"))
        rescue ActiveRecord::RecordNotUnique => error
          Rails.logger.error(
            "[::Api::V2::ScenarioUsers::RecordConversion] scenario_id=#{@scenario_id} error=#{error.class}: #{error.message}"
          )
          ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.order_created_successfully"))
        rescue ActiveRecord::RecordNotFound => error
          Rails.logger.error(
            "[::Api::V2::ScenarioUsers::RecordConversion] scenario_id=#{@scenario_id} error=#{error.class}: #{error.message}"
          )
          ::Api::V2::Result.new(body: { error: error.message }, status: :bad_request)
        end
      end
    end
  end
end
