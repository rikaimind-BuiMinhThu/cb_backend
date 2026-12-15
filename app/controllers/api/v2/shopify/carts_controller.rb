class Api::V2::Shopify::CartsController < ApplicationController
  include ::Api::V2::RendersResult

  skip_before_action :permision, only: [:cart_create, :cart_lines_add, :webhook]
  skip_before_action :verify_authenticity_token, only: [:cart_create, :cart_lines_add, :webhook]

  def product_variants
    render_result(shopify_cart.product_variants)
  end

  def product_variant
    render_result(shopify_cart.product_variant)
  end

  def cart_create
    render_result(shopify_cart.cart_create)
  end

  def cart_lines_add
    render_result(shopify_cart.cart_lines_add)
  end

  def webhook
    render_result(::Api::V2::Shopify::Webhook.new(params: params, raw_body: request.body.read).call)
  end

  private

  def shopify_cart
    @shopify_cart ||= ::Api::V2::Shopify::Cart.new(current_user: current_user, params: params)
  end
end
