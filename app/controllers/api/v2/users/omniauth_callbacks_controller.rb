class Api::V2::Users::OmniauthCallbacksController < ApplicationController
  include ::Api::V2::RendersResult

  skip_before_action :permision
  skip_before_action :verify_authenticity_token

  Devise.omniauth_providers.each do |provider|
    define_method provider do
      handle_with_omniauth
    end
  end

  def failure
    redirect_to after_omniauth_failure_path_for(resource_name)
    render_result(::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.error_3")))
  end

  private

  def handle_with_omniauth
    result = ::Api::V2::Users::OmniauthFacebook.new(access_token: params[:access_token]).call
    render_result(result)
  end
end
