module Api
  module V2
    module Messages
      class Save
        def self.call(action:, params:, message_params:)
          new(params: params, message_params: message_params).public_send(action)
        end

        def initialize(params:, message_params:)
          @params = params
          @message_params = message_params
        end

        def create
          ActiveRecord::Base.transaction do
            message = Message.new(@message_params)
            message_bag = MessageBag.find_by(id: @message_params[:message_bag_id])
            message.order_no = message_bag&.messages&.order(:order_no).last&.order_no.to_i + 1
            message.save!
            attach_children(message)
          end
          ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success"))
        rescue StandardError => error
          log_error("create", error)
          ::Api::V2::Result.unprocessable(message: error.to_s)
        end

        def update
          message = Message.find_by(id: @params[:id])
          return ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_message_bag")) if message.blank?

          ActiveRecord::Base.transaction do
            clear_children(message)
            message.update(@message_params)
            attach_children(message)
          end
          ::Api::V2::Result.ok(data: message)
        rescue StandardError => error
          log_error("update", error)
          ::Api::V2::Result.unprocessable(message: error.to_s)
        end

        def show
          message = Message.find_by(id: @params[:id])
          return ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_message_bag")) if message.blank?

          message_buttons = MessageButton.where(message: message)
          ::Api::V2::Result.ok(data: message, message_buttons: message_buttons)
        end

        private

        def attach_children(message)
          if @params[:message][:message_buttons].present?
            @params[:message][:message_buttons].each do |message_button_data|
              message_button = MessageButton.create!(
                message: message,
                button_type: message_button_data[:button_type],
                title: message_button_data[:title],
                content: message_button_data[:content],
                message_bag_id: message_button_data[:message_bag_id],
                is_purchase_button: message_button_data[:is_purchase_button]
              )
              next if message_button_data[:message_button_labels].blank?

              message_button_data[:message_button_labels].each do |message_button_label|
                MessageButtonLabel.create!(message_button: message_button, label_name: message_button_label[:label_name])
              end
            end
          end

          return unless @params[:message][:message_buttons].blank? && @params[:message][:free_input].present?

          free_input_params = @params[:message][:free_input]
          free_input = FreeInput.create!(
            message: message,
            format_check: free_input_params[:format_check],
            format_check_message: free_input_params[:format_check_message]
          )
          return if free_input_params[:free_input_labels].blank?

          free_input_params[:free_input_labels].each do |free_input_label|
            FreeInputLabel.create!(free_input: free_input, label_name: free_input_label[:label_name])
          end
        end

        def clear_children(message)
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
        end

        def log_error(action_name, error)
          Rails.logger.error("[::Api::V2::Messages::Save##{action_name}] #{error.class}: #{error.message}")
        end
      end
    end
  end
end
