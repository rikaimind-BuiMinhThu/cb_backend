class Api::V2::Managements::FileController < ApplicationController
  include ::Api::V2::RendersResult

  def index
    user_files = UserFile.select(:id, :file_url, :file_type).where(user_id: current_user.id)
    user_files = user_files.ransack(file_type_eq: params[:file_type]).result if params[:file_type].present?
    total = user_files.length
    user_files = user_files.page(params[:page])
    render_result(::Api::V2::Result.ok(data: user_files, total: total))
  end

  def create
    file_type = ""
    if %w[png jpg jpeg gif].include?(user_file_params[:file_type])
      file_type = "image"
    elsif ["mp4"].include?(user_file_params[:file_type])
      file_type = "mp4"
    elsif ["pdf"].include?(user_file_params[:file_type])
      file_type = "pdf"
    end
    user_file = UserFile.new(file_url: user_file_params[:file_url], file_type: file_type, user_id: current_user.id)
    user_file.save!
    render_result(::Api::V2::Result.ok(data: user_file))
  end

  def destroy
    user_file = UserFile.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_file"))) if user_file.blank?
    return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.not_have_permission"))) if user_file.user != current_user

    render_result(::Api::V2::UserFiles::Remove.call(user_file: user_file))
  end

  def presinged_aws
    result = ::Api::V2::UserFiles::Presign.call(
      file_type: user_file_params[:file_type],
      user_id: current_user.id,
      size: user_file_params[:size],
      timeplay: user_file_params[:timeplay]
    )
    return if result.nil?

    render_result(result)
  end

  private

  def user_file_params
    params.require(:user_file).permit(:file_url, :file_type, :size, :timeplay)
  end
end
