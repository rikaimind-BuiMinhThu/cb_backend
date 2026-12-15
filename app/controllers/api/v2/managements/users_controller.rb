class Api::V2::Managements::UsersController < ApplicationController
  include ::Api::V2::RendersResult

  def index
    return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.not_have_permission"))) if current_user.client?

    query = if current_user.admin_deel?
      { full_name_or_email_or_client_name_cont: params[:name], client_id_eq: params[:client_id] }
    else
      { full_name_or_email_or_client_name_cont: params[:name], client_id_eq: current_user.client_id }
    end
    @users = User.ransack(query).result(distinct: true).includes(:client)
    @total = @users.size
    @users = @users.order(created_at: :desc).page(params[:page])
  end

  def show
    user = User.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.not_found"))) if user.blank?
    unless current_user.admin_deel? || user.client_id == current_user.client_id || user.id == current_user.id
      return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.not_have_permission")))
    end

    render_result(::Api::V2::Result.ok(data: user))
  end

  def update
    user = User.find_by(id: params[:id])
    if params[:user][:email].present? && User.where("id <> ?", params[:id]).find_by(email: params[:user][:email]).present?
      return render_result(::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.email_duplicate")))
    end
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.not_found"))) if user.blank?
    unless current_user.admin_deel? || user.client_id == current_user.client_id || user.id == current_user.id
      return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.not_have_permission")))
    end

    if current_user.admin_deel?
      if params[:user][:password].blank? && params[:user][:password_confirmation].blank?
        user.attributes = admin_user_params
        user.save!(validate: false)
        return render_result(::Api::V2::Result.ok(data: user))
      elsif params[:user][:password] == params[:user][:password_confirmation]
        user.attributes = admin_with_password_user_params
        user.save!(validate: false)
        return render_result(::Api::V2::Result.ok(data: user))
      else
        return render_result(::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.password_confirm_not_comparing_with_password")))
      end
    end

    user.attributes = user_params
    user.save!(validate: false)
    render_result(::Api::V2::Result.ok(data: user))
  end

  def destroy
    return render_result(::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.cannot_delete_yourself"))) if current_user.id.to_s == params[:id].to_s

    user = User.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.not_found"))) if user.blank?
    unless current_user.admin_deel? || user.client_id == current_user.client_id || user.id == current_user.id
      return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.not_have_permission")))
    end
    return render_result(::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success"))) if user.destroy

    render_result(::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.fail")))
  end

  private

  def user_params
    params.require(:user).permit(
      :full_name, :english_name, :email, :business_division, :company_name, :department,
      :job_title, :post_code, :address, :language, :phone_number, :url
    )
  end

  def admin_user_params
    params.require(:user).permit(
      :full_name, :client_id, :english_name, :can_read, :can_write, :email, :business_division,
      :company_name, :department, :job_title, :post_code, :address, :language, :phone_number, :url
    )
  end

  def admin_with_password_user_params
    params.require(:user).permit(
      :full_name, :client_id, :english_name, :can_read, :can_write, :email, :password, :password_confirmation,
      :business_division, :company_name, :department, :job_title, :post_code, :address, :language, :phone_number, :url
    )
  end
end
