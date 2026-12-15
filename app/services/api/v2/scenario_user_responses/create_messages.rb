module Api
  module V2
    module ScenarioUserResponses
      class CreateMessages
        def self.call(scenario_id:, user_id:, msgs:)
          new(scenario_id: scenario_id, user_id: user_id, msgs: msgs).call
        end

        def initialize(scenario_id:, user_id:, msgs:)
          @scenario_id = scenario_id
          @user_id = user_id
          @msgs = msgs || []
        end

        def call
          if @user_id.blank?
            return ::Api::V2::Result.bad_request(
              message: I18n.t("api.v2.messages.missing_parameter", param: "user_id")
            )
          end

          records = @msgs.map do |msg|
            ScenarioUserResponseMessage.new(
              scenario_id: @scenario_id,
              user_id: @user_id,
              message_id: msg[:id],
              submit_type: msg[:type]
            )
          end

          unless records.all?(&:valid?)
            errors = records.flat_map { |record| record.errors.full_messages }
            return ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.save_failed"), errors: errors)
          end

          records.each(&:save)
          ::Api::V2::Result.created(data: records)
        end
      end
    end
  end
end
