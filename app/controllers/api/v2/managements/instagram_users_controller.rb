class Api::V2::Managements::InstagramUsersController < ApplicationController
  include Api::V2::RendersResult

  def index
    unless current_user.admin_deel? || current_user.admin_client?
      return render_result(Api::V2::Result.forbidden(message: "Not have permission"))
    end

    @instagram_users = InstagramUser.all
    if params[:instagram_user_name].present?
      @instagram_users = @instagram_users.where("username like ?", "%#{params[:instagram_user_name]}%")
    end
    if params[:client_name].present?
      @instagram_users = @instagram_users.joins(instagram_account: [user: :client]).where("clients.name like ?", "%#{params[:client_name]}%")
    end
    @instagram_users = @instagram_users.joins(:supporting_users).group(:id) if params[:supporting_users] == "true"
    @instagram_users = @instagram_users.where(instagram_account: current_user.instagram_account) if current_user.admin_client?
    @total = @instagram_users.length
    @instagram_users = @instagram_users.page(params[:page])
  end

  def show
    @instagram_user = InstagramUser.find_by(id: params[:id])
    return render_result(Api::V2::Result.not_found(message: "Not found")) if @instagram_user.blank?
    unless current_user.admin_deel? || (current_user.admin_client? && @instagram_user.instagram_account == current_user.instagram_account)
      return render_result(Api::V2::Result.forbidden(message: "Not have permission"))
    end
  end

  def update
    @instagram_user = InstagramUser.find_by(id: params[:id])
    return render_result(Api::V2::Result.not_found(message: "Not found")) if @instagram_user.blank?
    unless current_user.admin_deel? || (current_user.admin_client? && @instagram_user.instagram_account == current_user.instagram_account)
      return render_result(Api::V2::Result.forbidden(message: "Not have permission"))
    end

    @instagram_user.update(instagram_user_param)
    render_result(Api::V2::Result.ok(message: "success"))
  end

  private

  def instagram_user_param
    params.require(:instagram_user).permit(:status)
  end
end
