module Api
  module V2
    module SeleniumResults
      class Show
        def self.call(chatbot_id:, client_id:, id:)
          row = ::Api::V2::Lexica::BotOrders.find_row(chatbot_id: chatbot_id, client_id: client_id, id: id)
          return ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.not_found_2")) if row.blank?

          ::Api::V2::Result.ok(data: ::Api::V2::Lexica::BotOrders.detail_json(row))
        end
      end
    end
  end
end
