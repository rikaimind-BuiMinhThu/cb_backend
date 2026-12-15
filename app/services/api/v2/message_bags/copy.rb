module Api
  module V2
    module MessageBags
      class Copy
        def self.call(message_bag:, user_id:)
          new(message_bag: message_bag, user_id: user_id).call
        end

        def initialize(message_bag:, user_id:)
          @message_bag = message_bag
          @user_id = user_id
        end

        def call
          ActiveRecord::Base.transaction do
            CopyObject::MessageManager.new(@message_bag, "bag", @user_id).call
          end
          ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success_2"))
        rescue StandardError => error
          Rails.logger.error(
            "[::Api::V2::MessageBags::Copy] message_bag_id=#{@message_bag.id} error=#{error.class}: #{error.message}"
          )
          ::Api::V2::Result.unprocessable(message: error.message)
        end
      end
    end
  end
end
