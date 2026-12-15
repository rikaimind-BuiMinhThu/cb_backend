class Api::V2::MessageManagements::PersistentMenusController < ApplicationController
  include ::Api::V2::RendersResult

  skip_before_action :verify_authenticity_token
  before_action :check_instagram_connect

  def index
    @persistent_menus = PersistentMenu.where(instagram_account_id: current_user.instagram_account.id).includes(:message_bag)
  end

  def create
    persistent_menu = PersistentMenu.new(normalized_persistent_menu_params)
    persistent_menu.instagram_account_id = current_user.instagram_account.id
    unless PersistentMenu.validate_size!(persistent_menu.instagram_account_id)
      return render_result(::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.cannot_create_more")))
    end
    return render_result(::Api::V2::Result.ok(data: persistent_menu)) if persistent_menu.save

    render_result(::Api::V2::Result.unprocessable(message: persistent_menu.errors.full_messages.join(", "), errors: persistent_menu.errors.full_messages))
  end

  def show
    persistent_menu = PersistentMenu.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_persistent_menu"))) if persistent_menu.blank?
    if persistent_menu.instagram_account_id != current_user.instagram_account.id
      return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.user_cant_permission")))
    end

    render_result(::Api::V2::Result.ok(data: persistent_menu))
  end

  def update
    persistent_menu = PersistentMenu.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_persistent_menu"))) if persistent_menu.blank?
    if persistent_menu.instagram_account_id != current_user.instagram_account.id
      return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.user_cant_permission")))
    end

    if persistent_menu.update(normalized_persistent_menu_params)
      render_result(::Api::V2::Result.ok(data: persistent_menu))
    else
      render_result(::Api::V2::Result.unprocessable(message: persistent_menu.errors.full_messages.join(", "), errors: persistent_menu.errors.full_messages))
    end
  end

  def destroy
    persistent_menu = PersistentMenu.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_persistent_menu"))) if persistent_menu.blank?
    if persistent_menu.instagram_account_id != current_user.instagram_account.id
      return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.user_cant_permission")))
    end

    if persistent_menu.destroy
      render_result(::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success_2")))
    else
      render_result(::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.something_went_wrong_2")))
    end
  end

  def status
    return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.user_cant_permission"))) unless authorized_for_ig?(params[:ig_id])

    render_result(::Api::V2::PersistentMenus::Publish.status(instagram_account: current_user.instagram_account, ig_id: params[:ig_id]))
  end

  def turn_on
    return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.user_cant_permission"))) unless authorized_for_ig?(params[:ig_id])

    render_result(::Api::V2::PersistentMenus::Publish.turn_on(instagram_account: current_user.instagram_account, ig_id: params[:ig_id]))
  end

  def turn_off
    return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.user_cant_permission"))) unless authorized_for_ig?(params[:ig_id])

    render_result(::Api::V2::PersistentMenus::Publish.turn_off(instagram_account: current_user.instagram_account, ig_id: params[:ig_id]))
  end

  private

  def persistent_menu_params
    params.require(:persistent_menu).permit(:title, :message_bag_id, :url, :is_support)
  end

  def normalized_persistent_menu_params
    attrs = persistent_menu_params.to_h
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
