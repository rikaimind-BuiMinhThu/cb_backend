class Api::V2::Users::RegistrationsController < ApplicationController
  include ::Api::V2::RendersResult

  def create
    if current_user.client? || params[:user][:role] == "admin_deel" || params[:user][:role] == 0
      return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.not_have_permission")))
    end

    params[:user][:role] = :client if current_user.admin_client? || params[:user][:role].blank?
    params[:user][:client_id] = current_user.client_id if current_user.admin_client?
    user = User.new(user_params)
    if user.save
      render_result(::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success")))
    else
      render_result(::Api::V2::Result.unprocessable(message: user.errors.full_messages[0]))
    end
  end

  private

  def user_params
    params.require(:user).permit :full_name, :english_name, :email, :password, :role, :client_id
  end
end
