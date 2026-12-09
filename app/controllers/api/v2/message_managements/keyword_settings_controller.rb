class Api::V2::MessageManagements::KeywordSettingsController < ApplicationController
  include Api::V2::RendersResult

  skip_before_action :verify_authenticity_token

  def index
    instagram_account_ids = InstagramAccount.where(user: current_user).pluck(:id)
    @keywords = KeywordSetting.includes(:message_bag).where(instagram_account_id: instagram_account_ids)
    @total = @keywords.length
    @keywords = @keywords.page(params[:page]).per(15)
  end

  def active
    instagram_account_ids = InstagramAccount.where(user: current_user).pluck(:id)
    keywords = KeywordSetting.where(instagram_account_id: instagram_account_ids).active
    render_result(Api::V2::Result.ok(data: keywords))
  end

  def create
    instagram_account = InstagramAccount.find_by(id: params[:keyword_setting][:instagram_account_id])
    if instagram_account.blank? || instagram_account.user_id != current_user.id
      return render_result(Api::V2::Result.forbidden(message: "Not have permission"))
    end

    keyword = KeywordSetting.create(keyword_params)
    render_result(Api::V2::Result.ok(keyword: keyword))
  end

  def show
    keyword = KeywordSetting.find_by(id: params[:id])
    return render_result(Api::V2::Result.not_found(message: "Cannot find keyword")) if keyword.blank?
    if keyword.instagram_account.user_id != current_user.id
      return render_result(Api::V2::Result.forbidden(message: "Not have permission"))
    end

    render_result(Api::V2::Result.ok(data: keyword))
  end

  def update
    keyword = KeywordSetting.find_by(id: params[:id])
    return render_result(Api::V2::Result.not_found(message: "Cannot find keyword")) if keyword.blank?
    if keyword.instagram_account.user_id != current_user.id
      return render_result(Api::V2::Result.forbidden(message: "Not have permission"))
    end

    keyword.update(keyword_params)
    render_result(Api::V2::Result.ok(data: keyword))
  end

  def destroy
    keyword = KeywordSetting.find_by(id: params[:id])
    return render_result(Api::V2::Result.not_found(message: "Cannot find keyword")) if keyword.blank?
    if keyword.instagram_account.user_id != current_user.id
      return render_result(Api::V2::Result.forbidden(message: "Not have permission"))
    end

    if keyword.destroy
      render_result(Api::V2::Result.ok(keyword: "Success!"))
    else
      render_result(Api::V2::Result.unprocessable(message: "Something went wrong!"))
    end
  end

  private

  def keyword_params
    params.require(:keyword_setting).permit(
      :title, :keyword, :instagram_account_id, :is_dm, :is_story_comment, :is_post_comment,
      :is_live_comment, :message_bag_id, :is_active
    )
  end
end
