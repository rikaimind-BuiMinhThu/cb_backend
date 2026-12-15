module Api
  module V2
    module SeleniumResults
      class List
        def self.call(chatbot_id:, client_id:, filters:)
          new(chatbot_id: chatbot_id, client_id: client_id, filters: filters).call
        end

        def initialize(chatbot_id:, client_id:, filters:)
          @chatbot_id = chatbot_id
          @client_id = client_id
          @filters = filters
        end

        def call
          outcome = ::Api::V2::Lexica::BotOrders.list(
            chatbot_id: @chatbot_id,
            client_id: @client_id,
            result: @filters[:result],
            path: @filters[:path],
            start_date: @filters[:start_date],
            end_date: @filters[:end_date],
            page: @filters[:page]
          )
          if outcome[:error]
            error_body = outcome[:error].is_a?(Hash) ? outcome[:error] : { message: outcome[:error].to_s }
            return ::Api::V2::Result.new(body: error_body, status: :unprocessable_entity)
          end

          ::Api::V2::Result.ok(data: outcome[:data], total: outcome[:total])
        end
      end
    end
  end
end
