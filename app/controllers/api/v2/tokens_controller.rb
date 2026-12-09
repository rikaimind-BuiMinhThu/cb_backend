class Api::V2::TokensController < ApplicationController
  include Api::V2::RendersResult

  skip_before_action :permision, only: :create
  before_action :permision_refresh

  def create
    auth_token = JsonWebToken.encode(user_id: @current_user.id)
    render_result(Api::V2::Result.ok(message: "Success", token: auth_token))
  end

  private

  def authenticate_refresh_token!
    token = request.headers["Authorization"].split(" ").last rescue nil
    begin
      payload = token.nil? ? nil : JsonWebToken.decode_refresh(token)
    rescue JWT::ExpiredSignature, JWT::VerificationError => error
      Rails.logger.error("Api::V2::TokensController#authenticate_refresh_token! failed error=#{error.class}: #{error.message}")
      return render_result(Api::V2::Result.unauthorized(message: "Token expire"))
    rescue Exception => error
      Rails.logger.error("Api::V2::TokensController#authenticate_refresh_token! failed error=#{error.class}: #{error.message}")
      return render_result(Api::V2::Result.unauthorized(message: "You need to sign in before continuing."))
    end
    if payload.nil? || !JsonWebToken.valid_payload_refresh(payload.first)
      return render_result(Api::V2::Result.unauthorized(message: "You need to sign in before continuing."))
    end

    @current_user = User.find_by_id payload.first["user_id"]
  end

  def permision_refresh
    authenticate_refresh_token!
  end
end
