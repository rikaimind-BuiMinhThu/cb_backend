class Api::V2::ChatbotsController < ApplicationController
  skip_before_action :permision
  skip_before_action :verify_authenticity_token

  # respond_to :json

  def webhook
    result = inbound.verify_webhook(
      hub_mode: params['hub.mode'],
      hub_verify_token: params['hub.verify_token'],
      hub_challenge: params['hub.challenge']
    )
    render_inbound_result(result)
  end

  def webhook_callback
    result = inbound.webhook_callback
    render_inbound_result(result)
  end

  private

  def inbound
    @inbound ||= ::Api::V2::Instagram::Inbound.new(params: params)
  end

  def render_inbound_result(result)
    return head(result.status) if result.body.nil?

    render html: result.body.to_s.html_safe, status: result.status
  end
end