class Api::V2::InstagramUsers::SupportingUsersController < ApplicationController
  include Api::V2::RendersResult

  skip_before_action :verify_authenticity_token

  def destroy
    instagram_user = InstagramUser.find_by(id: params[:id])
    return render_result(Api::V2::Result.not_found(message: "Cannot find instagram user")) if instagram_user.blank?
    unless current_user.admin_deel? || (current_user.admin_client? && instagram_user.instagram_account == current_user.instagram_account)
      return render_result(Api::V2::Result.forbidden(message: "Not have permission"))
    end

    instagram_user.supporting_users.delete_all
    render_result(Api::V2::Result.ok(message: "Success destroy"))
  end
end
