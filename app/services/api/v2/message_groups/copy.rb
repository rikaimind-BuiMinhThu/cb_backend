module Api
  module V2
    module MessageGroups
      class Copy
        def self.call(message_group:, user_id:)
          new(message_group: message_group, user_id: user_id).call
        end

        def initialize(message_group:, user_id:)
          @message_group = message_group
          @user_id = user_id
        end

        def call
          ActiveRecord::Base.transaction do
            CopyObject::MessageManager.new(@message_group, "group", @user_id).call
          end
          ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success_2"))
        rescue StandardError => error
          Rails.logger.error(
            "[::Api::V2::MessageGroups::Copy] message_group_id=#{@message_group.id} error=#{error.class}: #{error.message}"
          )
          ::Api::V2::Result.unprocessable(message: error.message)
        end
      end
    end
  end
end
