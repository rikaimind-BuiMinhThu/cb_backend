class Api::V2::MessageManagements::IceBreakersController < ApplicationController
  include ::Api::V2::RendersResult

  skip_before_action :verify_authenticity_token
  before_action :check_instagram_connect

  def index
    @ice_breakers = IceBreaker.where(instagram_account_id: current_user.instagram_account.id).includes(:message_bag)
  end

  def create
    ice_breaker = IceBreaker.new(normalized_ice_breaker_params)
    ice_breaker.instagram_account_id = current_user.instagram_account.id
    unless IceBreaker.validate_size!(ice_breaker.instagram_account_id)
      return render_result(::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.cannot_create_more")))
    end
    return render_result(::Api::V2::Result.ok(data: ice_breaker)) if ice_breaker.save

    render_result(::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.something_went_wrong_2")))
  end

  def show
    ice_breaker = IceBreaker.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_ice_breaker"))) if ice_breaker.blank?
    if ice_breaker.instagram_account_id != current_user.instagram_account.id
      return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.user_cant_permission")))
    end

    render_result(::Api::V2::Result.ok(data: ice_breaker))
  end

  def update
    ice_breaker = IceBreaker.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_ice_breaker"))) if ice_breaker.blank?
    if ice_breaker.instagram_account_id != current_user.instagram_account.id
      return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.user_cant_permission")))
    end

    if ice_breaker.update(normalized_ice_breaker_params)
      render_result(::Api::V2::Result.ok(data: ice_breaker))
    else
      render_result(::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.something_went_wrong_2")))
    end
  end

  def destroy
    ice_breaker = IceBreaker.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_ice_breaker"))) if ice_breaker.blank?
    if ice_breaker.instagram_account_id != current_user.instagram_account.id
      return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.user_cant_permission")))
    end

    if ice_breaker.destroy
      render_result(::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success_2")))
    else
      render_result(::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.something_went_wrong_2")))
    end
  end

  def status
    return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.user_cant_permission"))) unless authorized_for_ig?(params[:ig_id])

    render_result(::Api::V2::IceBreakers::Publish.status(ig_id: params[:ig_id]))
  end

  def turn_on
    return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.user_cant_permission"))) unless authorized_for_ig?(params[:ig_id])

    render_result(::Api::V2::IceBreakers::Publish.turn_on(instagram_account: current_user.instagram_account, ig_id: params[:ig_id]))
  end

  def turn_off
    return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.user_cant_permission"))) unless authorized_for_ig?(params[:ig_id])

    render_result(::Api::V2::IceBreakers::Publish.turn_off(ig_id: params[:ig_id]))
  end

  private

  def ice_breaker_params
    params.require(:ice_breaker).permit(:question, :message_bag_id)
  end

  def normalized_ice_breaker_params
    attrs = ice_breaker_params.to_h
    attrs["message_bag_id"] = attrs["message_bag_id"].presence if attrs.key?("message_bag_id")
    attrs
  end

  def check_instagram_connect
    return if current_user.instagram_account.present?

    render_result(::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.you_need_connect_instagram_account_first")))
  end

  def authorized_for_ig?(ig_id)
    current_user.instagram_account.ig_id == ig_id
  end
end
