class Api::V2::SessionsController < ApplicationController
  include Api::V2::RendersResult

  skip_before_action :permision, only: [:create, :new]
  before_action :load_user_authentication, only: [:create]
  skip_before_action :verify_authenticity_token

  respond_to :json

  def new
  end

  def create
    auth_token = JsonWebToken.encode(user_id: @user.id)
    refresh_token = JsonWebToken.encode_refresh(user_id: @user.id)
    client = @user.client
    render_result(
      Api::V2::Result.ok(
        message: "Success",
        user: @user,
        token: auth_token,
        refresh_token: refresh_token,
        client: client
      )
    )
  end

  private

  def user_params
    params.require(:user).permit :email, :password
  end
end
