class Api::V2::Analytics::ScenarioCountsController < ApplicationController
  include ::Api::V2::RendersResult

  skip_before_action :permision, only: :update
  skip_before_action :verify_authenticity_token, only: :update

  def show
    return render_result(::Api::V2::Result.forbidden) unless current_user.admin_deel? || current_user.admin_client?

    result = ::Api::V2::Analytics::ScenarioCountShow.call(
      scenario_id: params[:id],
      begin_date: params[:begin_date],
      end_date: params[:end_date]
    )
    return render_result(result) unless result.success?

    @scenario = result.body[:scenario]
    @analytic_scenarios = result.body[:analytic_scenarios]
    @scenario_pages = result.body[:scenario_pages]
  end

  def update
    scenario = Scenario.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_scenario"))) if scenario.blank?

    analytic_scenario_data = params[:scenario_data]
    list_analytic_scenario_data = %w[
      pc tablet smartphone pc_conversion tablet_conversion smartphone_conversion
      pc_open_chatbot_window tablet_open_chatbot_window smartphone_open_chatbot_window
      pc_close_chatbot_window tablet_close_chatbot_window smartphone_close_chatbot_window
    ]
    if list_analytic_scenario_data.exclude?(analytic_scenario_data)
      return render_result(::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.invalid_scenario_data")))
    end

    analytic_scenario = AnalyticScenario.new(type_of_analytic: analytic_scenario_data, scenario: scenario)
    return render_result(::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success"))) if analytic_scenario.save

    render_result(
      ::Api::V2::Result.unprocessable(
        message: analytic_scenario.errors.full_messages.join(", "),
        errors: analytic_scenario.errors.full_messages
      )
    )
  end

  def download
    return render_result(::Api::V2::Result.forbidden) unless current_user.admin_deel? || current_user.admin_client?

    render_result(
      ::Api::V2::Analytics::ScenarioCountDownload.call(
        scenario_id: params[:id],
        begin_date: params[:begin_date],
        end_date: params[:end_date]
      )
    )
  end
end
