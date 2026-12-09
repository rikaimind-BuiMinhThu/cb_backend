class Api::V2::ShopifyController < ApplicationController
  skip_before_action :permision, only: [:cart_create, :cart_lines_add, :webhook]
  skip_before_action :verify_authenticity_token, only: [:cart_create, :cart_lines_add, :webhook]

  def product_variants
    result = shopify_cart.product_variants
    render json: result.body, status: result.status
  end

  def product_variant
    result = shopify_cart.product_variant
    render json: result.body, status: result.status
  end

  def cart_create
    result = shopify_cart.cart_create
    render json: result.body, status: result.status
  end

  def cart_lines_add
    result = shopify_cart.cart_lines_add
    render json: result.body, status: result.status
  end

  def webhook
    result = Api::V2::Shopify::Webhook.new(params: params, raw_body: request.body.read).call
    render json: result.body, status: result.status
  end

  private

  def shopify_cart
    @shopify_cart ||= Api::V2::Shopify::Cart.new(current_user: current_user, params: params)
  end
end