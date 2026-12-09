class Api::V2::Managements::ClientEmailsController < ApplicationController
  include Api::V2::RendersResult

  def index
    return render_result(Api::V2::Result.forbidden) unless current_user.admin_deel?

    @client_emails = ClientEmail.all
    @total = @client_emails.length
    @client_emails = @client_emails.page(params[:page])
  end

  def create
    return render_result(Api::V2::Result.forbidden) unless current_user.admin_deel?

    email = ClientEmail.new(email_params)
    email.client_id = params[:client_id]
    return render_result(Api::V2::Result.ok(message: "Success")) if email.save

    render_result(Api::V2::Result.unprocessable(message: email.errors.full_messages.join(", "), errors: email.errors.full_messages))
  end

  def update
    return render_result(Api::V2::Result.forbidden) unless current_user.admin_deel?

    email = ClientEmail.find_by(id: params[:id])
    return render_result(Api::V2::Result.not_found(message: "Cannot find email")) if email.blank?
    return render_result(Api::V2::Result.ok(message: "Success")) if email.update(email_params)

    render_result(Api::V2::Result.unprocessable(message: email.errors.full_messages.join(", "), errors: email.errors.full_messages))
  end

  def destroy
    return render_result(Api::V2::Result.forbidden) unless current_user.admin_deel?

    email = ClientEmail.find_by(id: params[:id])
    return render_result(Api::V2::Result.not_found(message: "Cannot find email")) if email.blank?
    return render_result(Api::V2::Result.ok(message: "Success")) if email.destroy

    render_result(Api::V2::Result.unprocessable(message: email.errors.full_messages.join(", "), errors: email.errors.full_messages))
  end

  private

  def email_params
    params.require(:email).permit(:email, :password)
  end
end
