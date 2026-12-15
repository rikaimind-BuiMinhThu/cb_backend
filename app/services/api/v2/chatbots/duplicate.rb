module Api
  module V2
    module Chatbots
      class Duplicate
        def self.call(current_user:, chatbot:)
          new(current_user: current_user).call(chatbot: chatbot)
        end

        def initialize(current_user:)
          @current_user = current_user
        end

        def call(chatbot:)
          ActiveRecord::Base.transaction do
            chatbot_dup = chatbot.dup
            chatbot_dup.user_id = @current_user.id
            chatbot_dup.icon = chatbot.icon
            chatbot_dup.need_np_deferred_payment = 'no'
            # add validate: false to create chatbot with id, it will rollback if chatbot_dup.save! does not pass in line below
            chatbot_dup.save!(validate: false)
            chatbot.scenarios.each do |scenario|
              scenario_dup = scenario.dup
              chatbot_dup.scenarios.build(scenario_dup.as_json)
            end

            chatbot_dup.save!

            UserChatbot.create!(user_id: @current_user.id,
                                chatbot_id: chatbot_dup.id,
                                role: 'bot_admin')
            ::Api::V2::Result.ok(data: chatbot_dup)
          end
        rescue StandardError => error
          Rails.logger.error("[::Api::V2::Chatbots::Duplicate] #{error.class}: #{error.message}")
          ::Api::V2::Result.unprocessable(message: error.message)
        end
      end
    end
  end
end