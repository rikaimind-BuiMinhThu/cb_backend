module Api
  module V2
    module Messages
      class Destroy
        def self.call(message_id:)
          new(message_id: message_id).call
        end

        def initialize(message_id:)
          @message_id = message_id
        end

        def call
          message = Message.find_by(id: @message_id)
          return ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_message_bag")) if message.blank?

          ActiveRecord::Base.transaction do
            message_buttons = MessageButton.where(message: message)
            message_buttons.each do |message_button|
              MessageButtonLabel.where(message_button_id: message_button.id).delete_all
            end
            message_buttons.delete_all

            free_inputs = FreeInput.where(message: message)
            free_inputs.each do |free_input|
              FreeInputLabel.where(free_input_id: free_input.id).delete_all
            end
            free_inputs.delete_all
            message.destroy
          end
          ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success_2"))
        rescue StandardError => error
          Rails.logger.error("[::Api::V2::Messages::Destroy] message_id=#{@message_id} error=#{error.class}: #{error.message}")
          ::Api::V2::Result.unprocessable(message: error.to_s)
        end
      end
    end
  end
end
