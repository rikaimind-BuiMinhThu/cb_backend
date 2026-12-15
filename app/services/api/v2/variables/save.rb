module Api
  module V2
    module Variables
      class Save
        def self.create(chatbot_id:, variable_attributes:)
          variable = Variable.new(variable_attributes)
          variable.chatbot_id = chatbot_id
          persist { variable.save! }
          ::Api::V2::Result.ok(data: variable)
        rescue StandardError => error
          log_error("create", error, chatbot_id: chatbot_id)
          ::Api::V2::Result.unprocessable(message: error.to_s)
        end

        def self.update(variable:, variable_attributes:)
          persist { variable.update!(variable_attributes) }
          ::Api::V2::Result.ok(data: variable)
        rescue StandardError => error
          log_error("update", error, variable_id: variable.id)
          ::Api::V2::Result.unprocessable(message: error.to_s)
        end

        def self.destroy(variable:)
          persist { variable.destroy! }
          ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success"))
        rescue StandardError => error
          log_error("destroy", error, variable_id: variable.id)
          ::Api::V2::Result.unprocessable(message: error.to_s)
        end

        def self.persist
          ActiveRecord::Base.transaction { yield }
        end

        def self.log_error(action, error, variable_id: nil, chatbot_id: nil)
          Rails.logger.error(
            "[::Api::V2::Variables::Save##{action}] variable_id=#{variable_id} chatbot_id=#{chatbot_id} " \
            "error=#{error.class}: #{error.message}"
          )
        end
      end
    end
  end
end
