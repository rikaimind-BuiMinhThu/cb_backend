class Api::V2::PaymentManagements::PaymentManagementsController < ApplicationController
  include ::Api::V2::RendersResult

  def show
    @chatbot = find_chatbot
    return if @chatbot.blank?
  end

  def update_consumption_tax
    @chatbot = find_chatbot(true)
    return if @chatbot.blank?

    if @chatbot.update(consumption_tax_params)
      return render_result(::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success")))
    end

    render_result(::Api::V2::Result.unprocessable(errors: @chatbot.errors.full_messages, message: @chatbot.errors.full_messages.join(", ")))
  end

  def update_specify_payment_gateway
    @chatbot = find_chatbot(true)
    return if @chatbot.blank?

    render_result(
      ::Api::V2::PaymentSettings::Update.specify_gateway(
        chatbot: @chatbot,
        gateway_attributes: specify_payment_gateway_params,
        variables: params[:specify_payment_gateway][:variables]
      )
    )
  end

  def update_settlement_fee
    @chatbot = find_chatbot(true)
    return if @chatbot.blank?

    render_result(
      ::Api::V2::PaymentSettings::Update.settlement_fee(
        chatbot: @chatbot,
        fee_attributes: settlement_fee_params,
        variables: params[:settlement_fee][:variables]
      )
    )
  end

  def update_shipping_fee
    @chatbot = find_chatbot(true)
    return if @chatbot.blank?

    render_result(
      ::Api::V2::PaymentSettings::Update.shipping_fee(
        chatbot: @chatbot,
        fee_attributes: shipping_fee_params,
        variables: params[:shipping_fee][:variables]
      )
    )
  end

  def update_np_deferred_payment
    @chatbot = find_chatbot(true)
    return if @chatbot.blank?

    render_result(
      ::Api::V2::PaymentSettings::Update.np_deferred(
        chatbot: @chatbot,
        payment_attributes: np_deferred_payment_params
      )
    )
  end

  private

  def consumption_tax_params
    params.require(:consumption_tax).permit(:include_tax, :sale_tax_rate, :calculate_one_yen)
  end

  def specify_payment_gateway_params
    params.require(:specify_payment_gateway).permit(:can_specify_payment, :specify_payment_variable_id)
  end

  def settlement_fee_params
    params.require(:settlement_fee).permit(:need_paid_settlement_fee, :settlement_fee_variable_id)
  end

  def shipping_fee_params
    params.require(:shipping_fee).permit(:need_paid_shipping_fee, :shipping_fee_variable_id)
  end

  def np_deferred_payment_params
    params.require(:np_deferred_payment).permit(
      :need_np_deferred_payment, :np_invoice_included, :np_maximum_amount,
      np_value_settlements_attributes: [:np_settlement_min_value, :np_settlement_max_value, :np_settlement_fee_value]
    )
  end

  def find_chatbot(editor_permission = false)
    unless current_user.admin_deel? || current_user.admin_client?
      render_result(::Api::V2::Result.forbidden)
      return
    end

    chatbot = Chatbot.find_by(id: params[:id])
    if chatbot.blank?
      render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_chatbot")))
      return
    end

    chatbot_roles = [:bot_admin, :editor]
    chatbot_roles.push(:reader) if editor_permission.blank?
    if current_user.admin_client? && chatbot.user_chatbots.where(role: chatbot_roles).pluck(:user_id).exclude?(current_user.id)
      render_result(::Api::V2::Result.forbidden)
      return
    end

    chatbot
  end
end
