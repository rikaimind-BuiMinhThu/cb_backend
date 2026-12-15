class Api::V2::PaymentManagements::PaymentGatewaysController < ApplicationController
  include ::Api::V2::RendersResult

  RETURN_FIELDS = [:id, :gateway_name, :payment_agency, :mode, :shop_id,
    :merchant_code, :sp_code, :terminal_id, :client_ip, :store_id, :user_id, :is_default,
    :token_js_url, :ipcode].freeze

  def index
    payment_gateways = PaymentGateway.select(RETURN_FIELDS).where(user_id: current_user.id)
    total = payment_gateways.length
    payment_gateways = payment_gateways.page(params[:page]) if params[:page] != "all"
    render_result(::Api::V2::Result.ok(data: payment_gateways, total: total))
  end

  def show
    payment = find_payment
    return if payment.blank?

    render_result(::Api::V2::Result.ok(data: payment))
  end

  def create
    return render_result(::Api::V2::Result.forbidden) unless current_user.admin_deel? || current_user.admin_client?

    payment = PaymentGateway.new(payment_create_params)
    payment.user = current_user
    if payment.zeus?
      payment.is_default = :no
    elsif current_user.payment_gateways.charge_gateways.is_default_yes.blank?
      payment.is_default = :yes
    end
    return render_result(::Api::V2::Result.ok(data: payment)) if payment.save

    render_result(::Api::V2::Result.unprocessable(errors: payment.errors.full_messages, message: payment.errors.full_messages.join(", ")))
  end

  def update
    payment = find_payment
    return if payment.blank?

    render_result(
      ::Api::V2::PaymentGateways::Update.call(
        payment: payment,
        current_user: current_user,
        payment_attributes: payment_update_params
      )
    )
  end

  def destroy
    payment = find_payment
    return if payment.blank?

    render_result(::Api::V2::PaymentGateways::Destroy.call(payment: payment, current_user: current_user))
  end

  private

  def payment_create_params
    params.require(:payment).permit(
      :gateway_name, :payment_agency, :mode, :shop_id, :shop_pass, :merchant_code, :sp_code,
      :terminal_id, :client_ip, :store_id, :token_js_url, :ipcode
    )
  end

  def payment_update_params
    permitted = params.require(:payment).permit(
      :gateway_name, :payment_agency, :mode, :shop_id, :shop_pass, :merchant_code, :sp_code,
      :terminal_id, :client_ip, :store_id, :is_default, :token_js_url, :ipcode
    )
    if permitted[:payment_agency] == "zeus" || PaymentGateway.find_by(id: params[:id])&.zeus?
      permitted = permitted.except(:is_default)
    end
    permitted
  end

  def find_payment
    unless current_user.admin_deel? || current_user.admin_client?
      render_result(::Api::V2::Result.forbidden)
      return nil
    end

    payment = PaymentGateway.select(RETURN_FIELDS).find_by(id: params[:id])
    if payment.blank? || payment.user != current_user
      render_result(::Api::V2::Result.forbidden)
      return nil
    end

    payment
  end
end
