module Api
  module V2
    module Messages
      class Move
        def self.call(message:, message_ids:)
          new(message: message, message_ids: message_ids).call
        end

        def initialize(message:, message_ids:)
          @message = message
          @message_ids = message_ids
        end

        def call
          return Api::V2::Result.unprocessable(message: "Error!") if @message_ids.blank?

          ids = @message_ids.map(&:to_i)
          if ids.index(@message.id).to_i + 1 == @message.order_no
            return Api::V2::Result.unprocessable(message: "Message not change")
          end

          ids.each_with_index do |id, index|
            Message.find_by(id: id)&.update order_no: index + 1
          end
          Api::V2::Result.ok(message: "Success!")
        end
      end
    end
  end
end