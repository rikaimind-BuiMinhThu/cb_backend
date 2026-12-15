class Api::V2::Analytics::ScenarioPagesController < ApplicationController
  include ::Api::V2::RendersResult

  skip_before_action :permision
  skip_before_action :verify_authenticity_token

  def create
    scenario_page = ScenarioPage.new(scenario_page_params)
    return render_result(::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success"))) if scenario_page.save

    render_result(
      ::Api::V2::Result.unprocessable(
        message: scenario_page.errors.full_messages.join(", "),
        errors: scenario_page.errors.full_messages
      )
    )
  end

  private

  def scenario_page_params
    params.require(:scenario_page).permit(:url, :scenario_id, :num_type)
  end
end
