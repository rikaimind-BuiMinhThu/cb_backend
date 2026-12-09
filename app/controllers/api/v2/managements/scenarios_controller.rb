class Api::V2::Managements::ScenariosController < ApplicationController
  skip_before_action :permision, only: [:preview, :get_scenario_selected]
  skip_before_action :verify_authenticity_token, only: [:preview, :get_scenario_selected]
  before_action :check_chatbot_present, except: [:preview, :get_scenario_selected, :get_list_scenario_by_client]

  def index
    scenarios = Scenario.where(chatbot_id: params[:chatbot_id])
    total = scenarios.length
    scenarios = scenarios.page(params[:page])
    render json: {code: 1, data: scenarios, total: total, scenario_selected: @chatbot.scenario_selected}
  end

  def show
    scenario = Scenario.find_by(id: params[:id])
    return render json: {code: 2, message: "Scenario not found"} if scenario.blank?
    render json: {code: 1, data: scenario.as_json.merge(scenario_type: scenario.scenario_type || 'payment')}
  end

  def preview
    render_result Api::V2::Scenarios::Preview.new.call(scenario_id: params[:id])
  end

  def subsc_store_catalog
    scenario = Scenario.find_by(id: params[:id], chatbot_id: @chatbot.id)
    return render json: { code: 2, message: "Scenario not found" } if scenario.blank?

    client = client_for_chatbot(@chatbot)
    credentials = scenario.subsc_store_api_credentials
    unless client&.subsc_store? && credentials.present?
      return render json: {
        code: 2,
        message: "サブスクストア API設定をシナリオで選択してください"
      }, status: :unprocessable_entity
    end

    catalog = SubscStore::Catalog.new(SubscStore::HttpClient.new(credentials)).as_json
    render json: { code: 1, data: catalog }
  rescue SubscStore::Error => error
    Rails.logger.error("Api::V2::Managements::ScenariosController#subsc_store_catalog failed id=#{params[:id]} error=#{error.class}: #{error.message}")
    render json: { code: 2, message: error.message }, status: :unprocessable_entity
  end

  def create
    render_result Api::V2::Scenarios::Save.new(params: params).create(scenario_attributes: scenario_params)
  end

  def update
    render_result Api::V2::Scenarios::Save.new(params: params).update(
      scenario_id: params[:id],
      scenario_attributes: scenario_params
    )
  end

  def destroy
    scenario = Scenario.find_by(id: params[:id])
    return render json: {code: 2, message: "Scenario not found"}, status: 404 if scenario.blank?
    ActiveRecord::Base.transaction do
      scenario.destroy!
    rescue StandardError => error
      Rails.logger.debug(error)
      return render json: {code: 2, message: error}, status: 500
    end
    render json: {code: 1, message: "Success"}
  end

  def detail_conversation
    @scenario = Scenario.find_by(id: params[:id])
    return render json: {code: 2, message: "Scenario not found"}, status: 404 if @scenario.blank?
    @client = @scenario.chatbot.user.client
    @landing_page_product_url = @client.respond_to?(:tamago_repeat) ? @scenario.tamago_repeat_config&.tamago_landing_page_url : @scenario.landing_page_product_url
  end

  def conversation
    result = Api::V2::Scenarios::Save.new(params: params, chatbot: @chatbot).conversation(scenario_id: params[:id])
    render_result(result)
  end

  def duplicate
    render_result Api::V2::Scenarios::Duplicate.new(params: params).call(scenario_id: params[:id])
  end

  def get_all
    scenarios = Scenario.select(:id, :name)
                        .where(chatbot_id: params[:chatbot_id])
    render json: {code: 1, data: scenarios}
  end

  def get_scenario_selected
    bot = Chatbot.find_by(id: params[:chatbot_id])
    return render json: { code: 2, message: "Chatbot not found" } if bot.blank?

    scenario = Scenario.find_by(id: bot.scenario_selected)
    if scenario.blank?
      return render json: { code: 2, message: "Scenario not found" }
    end

    extra = scenario.extra_config_hash
    conversation = Api::V2::Scenarios::Save.parse_scenario_conversation(scenario.conversation)
    messages = conversation.is_a?(Hash) ? (conversation["messages"] || []) : []
    client = bot.user&.client

    render json: {
      code: 1,
      data: {
        id: scenario.id,
        name: scenario.name,
        is_clear_landing_page_session: scenario.is_clear_landing_page_session,
        messages: messages,
        allowed_lp_domains: extra["allowed_lp_domains"] || [],
        lp_integration_mode: extra["lp_integration_mode"],
        amazon_pay_config: extra["amazon_pay_config"] || {},
        tag_firing: extra["tag_firing"] || {},
      },
      cart_system: client&.cart_system
    }
  end

  def get_list_scenario_by_client
    return render json: {code: 2, message: "No permission"} unless current_user.admin_deel?
    user_ids = User.admin_client.where(client_id: params[:client_id]).pluck(:id)
    chatbot_ids = Chatbot.where("user_id in (?)", user_ids).pluck(:id)
    return render json: {code: 2, message: "No data"} if chatbot_ids.length == 0
    scenarios = Scenario.select(:id, :name)
                        .where("chatbot_id in (?)", chatbot_ids)
    render json: {code: 1, data: scenarios}
  end

  private

  def render_result(result)
    return if result.body.nil? && result.status == :ok

    render json: result.body, status: result.status
  end

  def scenario_params
    params.require(:scenario).permit(:name, :scenario_type)
  end

  def client_for_chatbot(chatbot)
    return nil if chatbot&.user_id.blank?

    User.find_by(id: chatbot.user_id)&.client
  end

  def check_chatbot_present
    @chatbot = Chatbot.find_by(id: params[:chatbot_id])
    return render json: {code: 2, message: "Chatbot not found"} if @chatbot.blank?
    return if current_user.admin_deel?
    user_chatbot = UserChatbot.find_by(user_id: current_user.id, chatbot_id: params[:chatbot_id])
    return render json: {code: 2, message: "No permission"} if (user_chatbot.blank? || user_chatbot.reader?)
  end
end