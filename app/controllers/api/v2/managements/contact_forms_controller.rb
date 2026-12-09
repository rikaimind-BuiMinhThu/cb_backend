class Api::V2::Managements::ContactFormsController < ApplicationController
  skip_before_action :permision, only: :send_inquiry
  skip_before_action :verify_authenticity_token, only: :send_inquiry

  def send_inquiry
    result = Api::V2::ContactForms::SendInquiry.new(inquiry_params: inquiry_params).call
    render json: result.body, status: result.status
  end

  private

  def inquiry_params
    params.permit(
      :chatbot_id,
      :scenario_id,
      :form_template,
      fields: [
        :name,
        :email,
        :phone,
        :inquiry_type,
        :order_number,
        :product_name,
        :content
      ],
      email_settings: [
        :send_to_user,
        :send_to_staff,
        :user_email_id,
        :staff_email_id
      ]
    )
  end
end
