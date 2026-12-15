class Api::V2::InstagramUsers::CustomItemsController < ApplicationController
  include ::Api::V2::RendersResult

  skip_before_action :verify_authenticity_token

  def create
    return render_result(::Api::V2::Result.forbidden) unless current_user.admin_deel?

    custom_item = CustomItem.new(custom_item_params)
    return render_result(::Api::V2::Result.ok(data: custom_item)) if custom_item.save

    render_result(::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.something_went_wrong_2")))
  end

  def show
    custom_item = CustomItem.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_item"))) if custom_item.blank?

    render_result(::Api::V2::Result.ok(data: custom_item))
  end

  def update
    return render_result(::Api::V2::Result.forbidden) unless current_user.admin_deel?

    custom_item = CustomItem.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_item"))) if custom_item.blank?

    if custom_item.update(custom_item_params)
      render_result(::Api::V2::Result.ok(data: custom_item))
    else
      render_result(::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.something_went_wrong_2")))
    end
  end

  def destroy
    return render_result(::Api::V2::Result.forbidden) unless current_user.admin_deel?

    custom_item = CustomItem.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_item"))) if custom_item.blank?

    if custom_item.destroy
      render_result(::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success_2")))
    else
      render_result(::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.something_went_wrong_2")))
    end
  end

  private

  def custom_item_params
    params.require(:custom_item).permit(:title, :value, :instagram_user_id)
  end
end
