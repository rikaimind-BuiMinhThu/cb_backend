module Api
  module V2
    module ScenarioUserResponses
      class UpsertStatus
        def self.call(scenario_id:, user_input_id:, status:, mode: :create)
          new(
            scenario_id: scenario_id,
            user_input_id: user_input_id,
            status: status,
            mode: mode
          ).call
        end

        def initialize(scenario_id:, user_input_id:, status:, mode:)
          @scenario_id = scenario_id
          @user_input_id = user_input_id
          @status = status
          @mode = mode
        end

        def call
          case @mode.to_sym
          when :create
            create_status
          when :update
            update_status
          else
            ::Api::V2::Result.bad_request(message: I18n.t("api.v2.messages.unknown_mode"))
          end
        end

        private

        def create_status
          exist_record = ScenarioUserResponseStatus.find_by(
            scenario_id: @scenario_id,
            user_input_id: @user_input_id
          )
          return ::Api::V2::Result.ok(data: exist_record) if exist_record.present?

          status_record = ScenarioUserResponseStatus.new(
            scenario_id: @scenario_id,
            user_input_id: @user_input_id,
            status: @status
          )

          if status_record.save
            ::Api::V2::Result.created(data: status_record)
          else
            ::Api::V2::Result.unprocessable(
              message: I18n.t("api.v2.messages.save_failed"),
              errors: status_record.errors.full_messages
            )
          end
        end

        def update_status
          status_record = ScenarioUserResponseStatus.find_by(
            scenario_id: @scenario_id,
            user_input_id: @user_input_id
          )
          return ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.record_not_found")) if status_record.nil?

          if status_record.update(status: @status)
            ::Api::V2::Result.ok(data: status_record)
          else
            ::Api::V2::Result.unprocessable(
              message: I18n.t("api.v2.messages.update_failed"),
              errors: status_record.errors.full_messages
            )
          end
        end
      end
    end
  end
end
