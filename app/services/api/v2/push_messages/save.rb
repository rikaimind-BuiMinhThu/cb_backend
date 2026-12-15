module Api
  module V2
    module PushMessages
      class Save
        def self.create(chatbot:, push_message_attributes:, variables:)
          new(push_message_attributes: push_message_attributes, variables: variables).create(chatbot: chatbot)
        end

        def self.update(push_message:, push_message_attributes:, variables:)
          new(push_message_attributes: push_message_attributes, variables: variables).update(push_message: push_message)
        end

        def self.destroy(push_message:)
          new(push_message_attributes: nil, variables: nil).destroy(push_message: push_message)
        end

        def initialize(push_message_attributes:, variables:)
          @push_message_attributes = push_message_attributes
          @variables = variables
        end

        def create(chatbot:)
          push_message = nil
          ActiveRecord::Base.transaction do
            push_message = PushMessage.new(@push_message_attributes)
            push_message.chatbot = chatbot
            push_message.save!
            create_variables(push_message)
            ::Api::V2::PushMessages::Schedule.run_schedule_job(push_message)
          end
          ::Api::V2::Result.ok(message: push_message)
        rescue StandardError => error
          log_error("create", error)
          ::Api::V2::Result.unprocessable(message: error.to_s)
        end

        def update(push_message:)
          ActiveRecord::Base.transaction do
            push_message.push_message_variables.each(&:destroy!)
            push_message.update!(@push_message_attributes)
            create_variables(push_message)
            ::Api::V2::PushMessages::Schedule.run_schedule_job(push_message)
          end
          ::Api::V2::Result.ok(data: push_message)
        rescue StandardError => error
          log_error("update", error, push_message_id: push_message.id)
          ::Api::V2::Result.unprocessable(message: error.to_s)
        end

        def destroy(push_message:)
          ActiveRecord::Base.transaction do
            push_message.push_message_variables.each(&:destroy!)
            push_message.destroy!
          end
          ::Api::V2::Result.ok(message: push_message)
        rescue StandardError => error
          log_error("destroy", error, push_message_id: push_message.id)
          ::Api::V2::Result.unprocessable(message: error.to_s)
        end

        private

        def create_variables(push_message)
          return if @variables.blank?

          @variables.each do |variable|
            push_message_variable = PushMessageVariable.new(variable.permit(:variable_id, :operator, :value))
            push_message_variable.push_message = push_message
            push_message_variable.save!
          end
        end

        def log_error(action, error, push_message_id: nil)
          Rails.logger.error(
            "[::Api::V2::PushMessages::Save##{action}] push_message_id=#{push_message_id} error=#{error.class}: #{error.message}"
          )
          Array(error.backtrace).each { |line| Rails.logger.error(line) }
        end
      end
    end
  end
end
