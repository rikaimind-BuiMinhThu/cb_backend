module Api
  module V2
    module Scenarios
      class ListByClient
        def self.call(client_id:)
          new(client_id: client_id).call
        end

        def initialize(client_id:)
          @client_id = client_id
        end

        def call
          user_ids = User.admin_client.where(client_id: @client_id).pluck(:id)
          chatbot_ids = Chatbot.where("user_id in (?)", user_ids).pluck(:id)
          return ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.no_data")) if chatbot_ids.empty?

          scenarios = Scenario.select(:id, :name).where("chatbot_id in (?)", chatbot_ids)
          ::Api::V2::Result.ok(data: scenarios)
        end
      end
    end
  end
end
