class Api::V2::SessionsController < ApplicationController
  include ::Api::V2::RendersResult

  skip_before_action :permision, only: [:create, :new]
  before_action :authenticate_credentials!, only: [:create]
  skip_before_action :verify_authenticity_token

  respond_to :json

  def new
  end

  def create
    auth_token = JsonWebToken.encode(user_id: @user.id)
    refresh_token = JsonWebToken.encode_refresh(user_id: @user.id)
    client = @user.client
    render_result(
      ::Api::V2::Result.ok(
        message: I18n.t("api.v2.messages.success"),
        user: @user,
        token: auth_token,
        refresh_token: refresh_token,
        client: client
      )
    )
  end

  private

  def authenticate_credentials!
    @user = User.find_by(email: user_params[:email])
    return if @user&.valid_password?(user_params[:password])

    render_result(
      ::Api::V2::Result.unauthorized(
        message: I18n.t(
          "devise.failure.not_found_in_database",
          authentication_keys: User.authentication_keys.join("/")
        )
      )
    )
  end

  def user_params
    params.require(:user).permit :email, :password
  end
end
