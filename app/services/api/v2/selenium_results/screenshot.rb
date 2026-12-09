module Api
  module V2
    module SeleniumResults
      class Screenshot
        def self.call(chatbot_id:, client_id:, id:, screenshot_path: nil, mode: :main)
          row = Lexica::BotOrders.find_row(chatbot_id: chatbot_id, client_id: client_id, id: id)
          case mode.to_sym
          when :main
            if row.blank? || !Lexica::BotOrders.screenshot_available?(row)
              return Api::V2::Result.not_found(message: "not found")
            end

            bytes = AmazonWebServices::RpaScreenshotS3.read(row.screenshot_path)
            Api::V2::Result.ok(bytes: bytes, content_type: "image/png")
          when :step
            key = Lexica::BotOrders.step_screenshot_key(row, screenshot_path)
            return Api::V2::Result.not_found(message: "not found") if row.blank? || key.blank?

            bytes = AmazonWebServices::RpaScreenshotS3.read(key)
            Api::V2::Result.ok(bytes: bytes, content_type: "image/png")
          else
            Api::V2::Result.bad_request(message: "Unknown mode")
          end
        end
      end
    end
  end
end
