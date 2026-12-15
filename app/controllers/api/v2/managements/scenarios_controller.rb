class Api::V2::Managements::ScenariosController < ApplicationController
  include ::Api::V2::RendersResult

  skip_before_action :permision, only: [:preview, :get_scenario_selected]
  skip_before_action :verify_authenticity_token, only: [:preview, :get_scenario_selected]
  before_action :check_chatbot_present, except: [:preview, :get_scenario_selected, :get_list_scenario_by_client]

  def index
    scenarios = Scenario.where(chatbot_id: params[:chatbot_id])
    total = scenarios.length
    scenarios = scenarios.page(params[:page])
    render_result(::Api::V2::Result.ok(data: scenarios, total: total, scenario_selected: @chatbot.scenario_selected))
  end

  def show
    scenario = Scenario.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.scenario_not_found"))) if scenario.blank?

    render_result(::Api::V2::Result.ok(data: scenario.as_json.merge(scenario_type: scenario.scenario_type || "payment")))
  end

  def preview
    render_result(::Api::V2::Scenarios::Preview.new.call(scenario_id: params[:id]))
  end

  def subsc_store_catalog
    scenario = Scenario.find_by(id: params[:id], chatbot_id: @chatbot.id)
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.scenario_not_found"))) if scenario.blank?

    render_result(::Api::V2::Scenarios::Catalog.call(scenario: scenario, client: client_for_chatbot(@chatbot)))
  end

  def create
    render_result(::Api::V2::Scenarios::Save.new(params: params).create(scenario_attributes: scenario_params))
  end

  def update
    render_result(
      ::Api::V2::Scenarios::Save.new(params: params).update(
        scenario_id: params[:id],
        scenario_attributes: scenario_params
      )
    )
  end

  def destroy
    scenario = Scenario.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.scenario_not_found"))) if scenario.blank?

    render_result(::Api::V2::Scenarios::Destroy.call(scenario: scenario))
  end

  def detail_conversation
    @scenario = Scenario.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.scenario_not_found"))) if @scenario.blank?

    @client = @scenario.chatbot.user.client
    @landing_page_product_url = if @client.respond_to?(:tamago_repeat)
      @scenario.tamago_repeat_config&.tamago_landing_page_url
    else
      @scenario.landing_page_product_url
    end
  end

  def conversation
    result = ::Api::V2::Scenarios::Save.new(params: params, chatbot: @chatbot).conversation(scenario_id: params[:id])
    if result.success? && result.body.nil?
      @scenario = Scenario.find_by(id: params[:id])
      return
    end

    render_result(result)
  end

  def duplicate
    render_result(::Api::V2::Scenarios::Duplicate.new(params: params).call(scenario_id: params[:id]))
  end

  def get_all
    scenarios = Scenario.select(:id, :name).where(chatbot_id: params[:chatbot_id])
    render_result(::Api::V2::Result.ok(data: scenarios))
  end

  def get_scenario_selected
    render_result(::Api::V2::Scenarios::Selected.call(chatbot_id: params[:chatbot_id]))
  end

  def get_list_scenario_by_client
    return render_result(::Api::V2::Result.forbidden) unless current_user.admin_deel?

    render_result(::Api::V2::Scenarios::ListByClient.call(client_id: params[:client_id]))
  end

  private

  def scenario_params
    params.require(:scenario).permit(:name, :scenario_type)
  end

  def client_for_chatbot(chatbot)
    return nil if chatbot&.user_id.blank?

    User.find_by(id: chatbot.user_id)&.client
  end

  def check_chatbot_present
    @chatbot = Chatbot.find_by(id: params[:chatbot_id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.chatbot_not_found"))) if @chatbot.blank?
    return if current_user.admin_deel?

    user_chatbot = UserChatbot.find_by(user_id: current_user.id, chatbot_id: params[:chatbot_id])
    return render_result(::Api::V2::Result.forbidden) if user_chatbot.blank? || user_chatbot.reader?
  end
end
