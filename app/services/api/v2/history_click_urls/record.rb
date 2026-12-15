module Api
  module V2
    module HistoryClickUrls
      class Record
        def self.call(origin_url:, chatbot_id:, shorten_url:)
          new(origin_url: origin_url, chatbot_id: chatbot_id, shorten_url: shorten_url).call
        end

        def initialize(origin_url:, chatbot_id:, shorten_url:)
          @origin_url = origin_url
          @chatbot_id = chatbot_id
          @shorten_url = shorten_url
        end

        def call
          history_click_url = if @origin_url.include?(@shorten_url)
            HistoryClickUrl.find_by(
              shorten_code: @origin_url.gsub(@shorten_url, "").gsub("/", "").split("?")[0],
              chatbot_id: @chatbot_id
            )
          else
            HistoryClickUrl.find_by(origin_url: @origin_url, chatbot_id: @chatbot_id)
          end
          if history_click_url.blank?
            history_click_url = HistoryClickUrl.new(origin_url: @origin_url)
            history_click_url.chatbot_id = @chatbot_id
            history_click_url.num_of_click = 0
          end
          history_click_url.num_of_click += 1
          return ::Api::V2::Result.ok(message: history_click_url) if history_click_url.save

          ::Api::V2::Result.unprocessable(message: history_click_url.errors.full_messages)
        end
      end
    end
  end
end
