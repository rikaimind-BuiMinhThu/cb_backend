class Api::V2::Managements::PaymentHistoriesController < ApplicationController
  include Api::V2::RendersResult

  def create
    return render_result(Api::V2::Result.forbidden) unless current_user.admin_deel?
    return if params[:payment].blank?

    render_result(Api::V2::PaymentHistories::Create.call(payment_attributes: payment_params))
  end

  def show
    return render_result(Api::V2::Result.forbidden) unless current_user.admin_deel? || current_user.admin_client?

    render_result(Api::V2::PaymentHistories::Show.call(client_id: params[:id], page: params[:page]))
  end

  def update
    return render_result(Api::V2::Result.forbidden) unless current_user.admin_deel?

    payment = PaymentHistory.find_by(id: params[:id])
    return render_result(Api::V2::Result.not_found(message: "Data not found")) if payment.blank?

    return render_result(Api::V2::Result.ok(message: "Success")) if payment.update(payment_params)

    render_result(Api::V2::Result.unprocessable(message: "Fail"))
  end

  def destroy
    return render_result(Api::V2::Result.forbidden) unless current_user.admin_deel?

    payment = PaymentHistory.find_by(id: params[:id])
    return render_result(Api::V2::Result.not_found(message: "Data not found")) if payment.blank?
    return render_result(Api::V2::Result.ok(message: "Success")) if payment.destroy

    render_result(Api::V2::Result.unprocessable(message: "Fail"))
  end

  private

  def payment_params
    params.fetch(:payment, nil).permit(:client_id, :start_at, :end_at, :paid_at, :status, :price)
  end
end
