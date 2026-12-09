class Api::V2::Users::OmniauthCallbacksController < ApplicationController
  skip_before_action :permision
  skip_before_action :verify_authenticity_token

  Devise.omniauth_providers.each do |provider|
    define_method provider do
      handle_with_omniauth
    end
  end

  def failure
    redirect_to after_omniauth_failure_path_for(resource_name)
    render json: {code: 2, message: "error"}
  end

  private
  def handle_with_omniauth
    result = Api::V2::Users::OmniauthFacebook.new(access_token: params[:access_token]).call
    render json: result.body, status: 200
  end
end