class Api::V2::InstagramSettingsController < ApplicationController
  include ::Api::V2::RendersResult

  skip_before_action :verify_authenticity_token

  def index
    @instagram_accounts = InstagramAccount.where(user_id: current_user.id)
                                          .includes(:post_comment_bag, :story_comment_bag, :live_comment_bag, :default_reply_bag)
  end

  def profile
    render_result(::Api::V2::InstagramSettings::Profile.call(instagram_account: current_user.instagram_account))
  end

  def show
    instagram_account = InstagramAccount.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_instagram_setting"))) if instagram_account.blank?
    if instagram_account.user_id != current_user.id
      return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.user_cant_permission")))
    end

    render_result(::Api::V2::Result.ok(data: instagram_account))
  end

  def logout_fb
    ig_account = InstagramAccount.find_by(ig_id: params[:ig_id], user_id: current_user.id)
    ig_account.update(page_access_token: nil) if ig_account
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_instagram_account"))) if ig_account.blank?

    render_result(::Api::V2::Result.ok(message: I18n.t("api.v2.messages.logout_success")))
  end

  def update
    instagram_account = InstagramAccount.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_instagram_account"))) if instagram_account.blank?
    if instagram_account.user_id != current_user.id
      return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.user_cant_permission")))
    end

    permitted = params.require(:instagram_setting).permit(
      :post_comment_bag_id, :story_comment_bag_id, :live_comment_bag_id, :default_reply_bag_id
    )
    unless instagram_account.update(
      post_comment_bag_id: permitted[:post_comment_bag_id].presence,
      story_comment_bag_id: permitted[:story_comment_bag_id].presence,
      live_comment_bag_id: permitted[:live_comment_bag_id].presence,
      default_reply_bag_id: permitted[:default_reply_bag_id].presence
    )
      return render_result(
        ::Api::V2::Result.unprocessable(
          message: instagram_account.errors.full_messages.join(", "),
          errors: instagram_account.errors.full_messages
        )
      )
    end

    render_result(::Api::V2::Result.ok(data: instagram_account.reload))
  end

  def change_status
    instagram_account = InstagramAccount.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_instagram_account"))) if instagram_account.blank?
    if instagram_account.user_id != current_user.id
      return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.user_cant_permission")))
    end

    instagram_setting = params[:instagram_setting]
    if instagram_setting[:post_comment_bag_status].present? && InstagramAccount.post_comment_bag_statuses.exclude?(instagram_setting[:post_comment_bag_status])
      return render_result(::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.invalid_data")))
    end
    if instagram_setting[:story_comment_bag_status].present? && InstagramAccount.story_comment_bag_statuses.exclude?(instagram_setting[:story_comment_bag_status])
      return render_result(::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.invalid_data")))
    end
    if instagram_setting[:live_comment_bag_status].present? && InstagramAccount.live_comment_bag_statuses.exclude?(instagram_setting[:live_comment_bag_status])
      return render_result(::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.invalid_data")))
    end

    instagram_account.post_comment_bag_status = instagram_setting[:post_comment_bag_status] unless instagram_setting[:post_comment_bag_status].nil?
    instagram_account.story_comment_bag_status = instagram_setting[:story_comment_bag_status] unless instagram_setting[:story_comment_bag_status].nil?
    instagram_account.live_comment_bag_status = instagram_setting[:live_comment_bag_status] unless instagram_setting[:live_comment_bag_status].nil?
    return render_result(::Api::V2::Result.ok(data: instagram_account)) if instagram_account.save

    render_result(::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.error_3")))
  end

  def connect
    return render_result(::Api::V2::Result.unauthorized(message: I18n.t("api.v2.messages.unauthorized"))) if current_user.blank?

    render_result(
      ::Api::V2::InstagramSettings::Connect.call(
        user_id: current_user.id,
        ig_id: params[:ig_id],
        page_id: params[:page_id],
        page_access_token: params[:page_access_token],
        fb_auth_response: params[:fb_AuthResponse]
      )
    )
  end

  def destroy
    instagram_account = InstagramAccount.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_instagram_setting"))) if instagram_account.blank?
    if instagram_account.user_id != current_user.id
      return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.user_cant_permission")))
    end

    if instagram_account.destroy
      render_result(::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success_2")))
    else
      render_result(::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.fail_2")))
    end
  end
end
