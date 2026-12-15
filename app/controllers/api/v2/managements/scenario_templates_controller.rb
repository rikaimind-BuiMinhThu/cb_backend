class Api::V2::Managements::ScenarioTemplatesController < ApplicationController
  include ::Api::V2::RendersResult
  include ::Api::V2::Concerns::ScenarioContentPersistence

  skip_before_action :verify_authenticity_token
  before_action :require_admin_deel!, except: [:index]
  before_action :set_scenario_template, only: [:show, :destroy, :detail_conversation, :conversation]

  def index
    templates = ScenarioTemplate.select(:id, :name, :scenario_type, :updated_at).order(updated_at: :desc)
    render_result(::Api::V2::Result.ok(data: templates))
  end

  def show
    render_result(::Api::V2::Result.ok(data: @scenario_template))
  end

  def create
    template = ScenarioTemplate.new(scenario_template_params)
    template.created_by_id = current_user.id
    template.scenario_type = params[:scenario_type] || "payment" if template.scenario_type.blank?
    template.save!
    render_result(::Api::V2::Result.ok(data: template))
  rescue ActiveRecord::RecordInvalid => error
    Rails.logger.error("::Api::V2::Managements::ScenarioTemplatesController#create failed error=#{error.class}: #{error.message}")
    render_result(::Api::V2::Result.unprocessable(message: error.record.errors.full_messages.join(", ")))
  rescue StandardError => error
    Rails.logger.error(error)
    render_result(::Api::V2::Result.internal_error(message: error.message))
  end

  def destroy
    @scenario_template.destroy!
    render_result(::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success")))
  rescue StandardError => error
    Rails.logger.error(error)
    render_result(::Api::V2::Result.internal_error(message: error.message))
  end

  def detail_conversation
    @landing_page_product_url = @scenario_template.landing_page_product_url
  end

  def conversation
    @scenario_template.name = params[:scenario_name] if params[:scenario_name].present?
    apply_scenario_content_params!(@scenario_template)
    render_result(::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success")))
  rescue StandardError => error
    Rails.logger.error(error)
    render_result(::Api::V2::Result.internal_error(message: error.message))
  end

  private

  def require_admin_deel!
    return if current_user.admin_deel?

    render_result(::Api::V2::Result.forbidden)
  end

  def set_scenario_template
    @scenario_template = ScenarioTemplate.find_by(id: params[:id])
    return if @scenario_template.present?

    render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.template_not_found")))
  end

  def scenario_template_params
    params.require(:scenario_template).permit(:name, :scenario_type)
  end
end
