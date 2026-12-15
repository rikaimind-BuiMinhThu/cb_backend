class Api::V2::MessageManagements::MessageBagsController < ApplicationController
  include ::Api::V2::RendersResult

  skip_before_action :verify_authenticity_token

  def create
    message_bag = MessageBag.create(message_bag_params)
    render_result(::Api::V2::Result.ok(data: message_bag))
  end

  def show
    @message_bag = MessageBag.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_message_bag"))) if @message_bag.blank?
    if @message_bag.message_group.user_id != current_user.id
      return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.user_cant_permission")))
    end

    @messages = Message.where(message_bag: @message_bag).order(:order_no)
  end

  def update
    message_bag = MessageBag.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_message_bag"))) if message_bag.blank?
    if message_bag.message_group.user_id != current_user.id
      return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.user_cant_permission")))
    end

    message_bag.update(message_bag_params)
    render_result(::Api::V2::Result.ok(data: message_bag))
  end

  def destroy
    message_bag = MessageBag.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.message_bag_not_found_ja"))) if message_bag.blank?
    if message_bag.message_group.user_id != current_user.id
      return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.permission_denied_ja")))
    end

    reason = MessageBagForm.new(message_bag, current_user).delete_block_reason
    return render_result(::Api::V2::Result.unprocessable(message: reason)) if reason.present?

    if message_bag.destroy
      render_result(::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success_2")))
    else
      render_result(::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.delete_failed_ja")))
    end
  end

  def copy
    message_bag = MessageBag.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_message_bag"))) if message_bag.blank?
    if message_bag.message_group.user_id != current_user.id
      return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.user_cant_permission")))
    end

    render_result(::Api::V2::MessageBags::Copy.call(message_bag: message_bag, user_id: current_user.id))
  end

  def move
    message_bag = MessageBag.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_message_bag"))) if message_bag.blank?
    if message_bag.message_group.user_id != current_user.id
      return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.user_cant_permission")))
    end

    new_message_group = MessageGroup.find_by(id: params[:message_group_id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_message_group"))) if new_message_group.blank?
    if new_message_group.user_id != current_user.id
      return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.user_cant_permission")))
    end

    message_bag.update(message_group_id: params[:message_group_id])
    render_result(::Api::V2::Result.ok(data: message_bag))
  end

  private

  def message_bag_params
    params.require(:message_bag).permit(:message_group_id, :bag_name)
  end
end
