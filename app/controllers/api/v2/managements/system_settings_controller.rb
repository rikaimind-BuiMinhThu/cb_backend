class Api::V2::Managements::SystemSettingsController < ApplicationController
  include ::Api::V2::RendersResult

  skip_before_action :verify_authenticity_token

  def show
    return render_result(::Api::V2::Result.forbidden) unless current_user.admin_deel?

    render_result(::Api::V2::SystemSettings::LexicaChromeLimit.call(action: :show))
  end

  def update
    return render_result(::Api::V2::Result.forbidden) unless current_user.admin_deel?

    render_result(
      ::Api::V2::SystemSettings::LexicaChromeLimit.call(
        action: :update,
        value: params[:lexica_max_chrome]
      )
    )
  end
end
