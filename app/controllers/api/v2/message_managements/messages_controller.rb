class Api::V2::MessageManagements::MessagesController < ApplicationController
  include ::Api::V2::RendersResult

  skip_before_action :verify_authenticity_token

  def create
    render_result(::Api::V2::Messages::Save.create(message_attributes: message_params, raw_message: params[:message]))
  end

  def show
    message = Message.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_message_bag"))) if message.blank?

    message_buttons = MessageButton.where(message: message)
    render_result(::Api::V2::Result.ok(data: message, message_buttons: message_buttons))
  end

  def update
    message = Message.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_message_bag"))) if message.blank?

    render_result(
      ::Api::V2::Messages::Save.update(message: message, message_attributes: message_params, raw_message: params[:message])
    )
  end

  def destroy
    message = Message.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_message_bag"))) if message.blank?

    render_result(::Api::V2::Messages::Save.destroy(message: message))
  end

  def move
    message = Message.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_message_bag"))) if message.blank?

    render_result(::Api::V2::Messages::Move.new(message: message, message_ids: params[:messages]).call)
  end

  private

  def message_params
    permitted = params.require(:message).permit(
      :message_bag_id, :message_value, :message_type, :img_value, :preview_past_post_url
    )
    if action_name == "update" && permitted[:img_value].present?
      permitted.delete(:img_value) unless permitted[:img_value].to_s.start_with?("data:image")
    end
    permitted
  end
end
