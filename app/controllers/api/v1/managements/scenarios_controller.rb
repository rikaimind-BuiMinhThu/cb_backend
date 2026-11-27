class Api::V1::Managements::ScenariosController < ApplicationController
  include ScenarioContentPersistence

  skip_before_action :permision, only: [:preview, :get_scenario_selected]
  skip_before_action :verify_authenticity_token, only: [:preview, :get_scenario_selected]
  before_action :check_chatbot_present, except: [:preview, :get_scenario_selected, :get_list_scenario_by_client]

  SCAN_REGEX = /\{\{(.*?)\}\}/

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
    scenario = Scenario.find_by(id: params[:id])
    return render json: {code: 2, message: "Scenario not found"} if scenario.blank?
    scenario_conversation = scenario.conversation
    # variables = Variable.where(variable_name: scenario_conversation.scan(/\{\{(.*?)\}\}/).flatten).each do |variable|
    #   scenario_conversation.gsub!("{{#{variable.variable_name}}}", variable.default_value)
    # end
    variables = Variable.select(:variable_name, :default_value)
                        .where(chatbot_id: scenario.chatbot_id)
                        .where(variable_name: scenario_conversation.scan(/\{\{(.*?)\}\}/).flatten) if scenario_conversation.present?

    all_variables = Variable.select(:variable_name, :default_value)
                            .where(chatbot_id: scenario.chatbot_id)

    chatbot = Chatbot.select(:id, :main_color, :main_color_other, :icon, :opening_bot_icon, :closing_bot_icon, :title, :subtitle, :withdrawal_prevention_status,
                             :withdrawal_prevention_link_url, :withdrawal_prevention_image_url, :design_settings, :user_id, :design_type)
                     .find_by(id: scenario.chatbot_id)


    client = client_for_chatbot(chatbot)
    client_cart_system = client&.cart_system

    render json: {
      code: 1,
      data: {
        id: scenario.id,
        name: scenario.name,
        chatbot_id: scenario.chatbot_id,
        scenario_type: scenario.scenario_type || 'payment',
        merchandise_id: scenario.merchandise_id_for_api,
        is_used_crosssell: scenario.is_used_crosssell,
        product_id_cross_sell: scenario.product_id_cross_sell_for_api,
        is_clear_landing_page_session: scenario.is_clear_landing_page_session,
        extra_config: scenario.merged_extra_config_with(client),
        order_execution_mode: scenario.resolved_order_execution_mode,
        conversation: scenario_conversation ? JSON.parse(scenario_conversation) : "",
        created_at: scenario.created_at,
        updated_at: scenario.updated_at
      },
      variables: variables ? variables : "",
      chatbot: {
        id: chatbot.id,
        main_color: chatbot.main_color,
        main_color_other: chatbot.main_color_other,
        design_type: chatbot.design_type,
        icon: chatbot.icon,
        title: chatbot.title,
        subtitle: chatbot.subtitle,
        withdrawal_prevention_status: chatbot.withdrawal_prevention_status,
        withdrawal_prevention_link_url: chatbot.withdrawal_prevention_link_url,
        withdrawal_prevention_image_url: chatbot.withdrawal_prevention_image_url,
        is_used_custom_css: scenario.is_used_custom_css,
        custom_css_content: scenario.custom_css_content,
        is_used_thanks_message: scenario.is_used_thanks_message,
        thanks_message_html: scenario.thanks_message_html,
        is_used_err_msg_by_js: scenario.is_used_err_msg_by_js,
        err_msg_js_code: scenario.err_msg_js_code,
        err_msg_setting_mode: scenario.err_msg_setting_mode,
        err_msg_field_selectors: scenario.err_msg_field_selectors,
        err_msg_form_selectors: scenario.err_msg_form_selectors,
        launch_button_selectors: scenario.launch_button_selectors,
        is_used_custom_js_code: scenario.is_used_custom_js_code,
        timer_config: scenario.timer_config ? JSON.parse(scenario.timer_config) : "",
        head_custom_js_code: scenario.head_custom_js_code,
        top_body_custom_js_code: scenario.top_body_custom_js_code,
        bottom_body_custom_js_code: scenario.bottom_body_custom_js_code,
        is_used_html_ugc: scenario.is_used_html_ugc,
        is_ugc_instagram: scenario.is_ugc_instagram,
        is_ugc_tiktok: scenario.is_ugc_tiktok,
        is_ugc_review: scenario.is_ugc_review,
        ugc_env: scenario.ugc_env.presence || 'staging',
        html_ugc_config_content: scenario.html_ugc_config_content,
        client_cart_system: client_cart_system,
        order_result_mode: scenario.order_result_mode.presence || "wait",
        execution_policy: scenario.execution_policy,
        order_execution_mode: scenario.resolved_order_execution_mode,
        is_used_message_loaded_past: scenario.is_used_message_loaded_past,
        opening_bot_icon: chatbot.opening_bot_icon,
        closing_bot_icon: chatbot.closing_bot_icon,
        use_fullwidth_chatbot_mobile: scenario.use_fullwidth_chatbot_mobile,
        tag_firing: scenario.extra_config_hash["tag_firing"] || {}
      },
      all_variables: all_variables,
      design_settings: chatbot.design_settings ? JSON.parse(chatbot.design_settings) : ""
    }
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
    render json: { code: 2, message: error.message }, status: :unprocessable_entity
  end

  def create
    scenario = Scenario.new(scenario_params)
    scenario.chatbot_id = params[:chatbot_id]
    scenario.scenario_type = params[:scenario_type] || 'payment' if scenario.scenario_type.blank?

    template = nil
    if params[:template_id].present?
      template = ScenarioTemplate.find_by(id: params[:template_id])
      return render json: { code: 2, message: "Template not found" } if template.blank?

      template.apply_to!(scenario)
    end

    ActiveRecord::Base.transaction do
      scenario.save!
      template.provision_variables_for!(scenario) if template.present?
    rescue StandardError => error
      Rails.logger.debug(error)
      return render json: {code: 2, message: error}, status: 500
    end
    render json: {code: 1, data: scenario}
  end

  def update
    scenario = Scenario.find_by(id: params[:id])
    return render json: {code: 2, message: "Scenario not found"}, status: 404 if scenario.blank?
    ActiveRecord::Base.transaction do
      scenario.update!(scenario_params)
    rescue StandardError => error
      Rails.logger.debug(error)
      return render json: {code: 2, message: error}, status: 500
    end
    render json: {code: 1, data: scenario}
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
    @scenario = Scenario.find_by(id: params[:id])
    return render json: {code: 2, message: "Scenario not found"}, status: 404 if @scenario.blank?
    client = @chatbot.user.client
    ActiveRecord::Base.transaction do
      build_tamago_repeat_config if client.respond_to?(:tamago_repeat)
      if params["landing_page_product_url"].present?
        @scenario.landing_page_product_url = params["landing_page_product_url"]
      else
        @scenario.landing_page_product_url = params["landing_page_product_url"]
      end
      @scenario.conversation = JSON.generate(params[:conversation].as_json) if params[:conversation].present?
      @scenario.name = params[:scenario_name]
      @scenario.scenario_type = params[:scenario_type] if params[:scenario_type].present?
      if @scenario.shopify_payment_merchandise_context?
        if params.key?(:merchandise_id) || params.key?("merchandise_id")
          merch_param = params[:merchandise_id].to_s.strip
          @scenario.merchandise_id =
            if merch_param.blank?
              nil
            elsif merch_param.start_with?("gid://shopify/ProductVariant/")
              merch_param
            else
              "gid://shopify/ProductVariant/#{merch_param}"
            end
        end
        @scenario.is_used_crosssell = params[:is_used_crosssell]
        if @scenario.is_used_crosssell && (params.key?(:product_id_cross_sell) || params.key?("product_id_cross_sell"))
          cross_param = params[:product_id_cross_sell].to_s.strip
          @scenario.product_id_cross_sell =
            if cross_param.blank?
              nil
            elsif cross_param.start_with?("gid://shopify/ProductVariant/")
              cross_param
            else
              "gid://shopify/ProductVariant/#{cross_param}"
            end
        else
          @scenario.product_id_cross_sell = nil
        end
      else
        @scenario.merchandise_id = nil
        @scenario.is_used_crosssell = false
        @scenario.product_id_cross_sell = nil
      end
      Lexica::ScenarioAssigner.call(scenario: @scenario, client: client, params: params)
      @scenario.is_use_only_regular_order = params[:is_use_only_regular_order]
      apply_execution_policy!(@scenario)
      @scenario.is_used_custom_css = params[:is_used_custom_css]
      @scenario.custom_css_content = params[:custom_css_content]
      @scenario.is_used_thanks_message = params[:is_used_thanks_message]
      @scenario.thanks_message_html = params[:thanks_message_html]
      @scenario.is_used_err_msg_by_js = params[:is_used_err_msg_by_js]
      @scenario.err_msg_js_code = params[:err_msg_js_code]
      @scenario.err_msg_setting_mode = params[:err_msg_setting_mode] if params.key?(:err_msg_setting_mode)
      @scenario.err_msg_field_selectors = params[:err_msg_field_selectors]
      @scenario.err_msg_form_selectors = params[:err_msg_form_selectors]
      @scenario.launch_button_selectors = params[:launch_button_selectors]
      @scenario.is_used_custom_js_code = params[:is_used_custom_js_code]
      @scenario.head_custom_js_code = params[:head_custom_js_code]
      @scenario.top_body_custom_js_code = params[:top_body_custom_js_code]
      @scenario.bottom_body_custom_js_code = params[:bottom_body_custom_js_code]
      @scenario.is_used_html_ugc = params[:is_used_html_ugc]
      @scenario.is_ugc_instagram = params[:is_ugc_instagram]
      @scenario.is_ugc_tiktok = params[:is_ugc_tiktok]
      @scenario.is_ugc_review = params[:is_ugc_review]
      @scenario.ugc_env = params[:ugc_env].presence || 'staging'
      @scenario.html_ugc_config_content = params[:html_ugc_config_content]
      @scenario.timer_config = JSON.generate(params[:timer_config].as_json) if params[:timer_config].present?
      @scenario.is_used_message_loaded_past = params[:is_used_message_loaded_past]
      @scenario.use_fullwidth_chatbot_mobile = params[:use_fullwidth_chatbot_mobile]
      @scenario.is_clear_landing_page_session = params[:is_clear_landing_page_session]
      apply_extra_config!(@scenario)
      if params.key?(:order_execution_mode) || params.key?("order_execution_mode")
        mode = params[:order_execution_mode]
        @scenario.order_execution_mode = mode.present? ? mode : nil
      end
      if params.key?(:subsc_store_api_configuration_id) || params.key?("subsc_store_api_configuration_id")
        config_id = params[:subsc_store_api_configuration_id]
        @scenario.subsc_store_api_configuration_id = config_id.present? ? config_id : nil
      end
      assign_subsc_store_extra_config
      unless @scenario.subsc_store_product_config_complete?
        return render json: {
          code: 2,
          message: "商品IDまたはコースIDを設定してください（サブスクストア APIのみ）"
        }, status: :unprocessable_entity
      end
      @scenario.save!
    rescue ActiveRecord::RecordInvalid => error
      Rails.logger.error(
        "[Scenarios#conversation] scenario_id=#{@scenario&.id} validation=#{error.record.errors.full_messages.join(', ')}"
      )
      return render json: {
        code: 2,
        message: error.record.errors.full_messages.join(", ")
      }, status: :unprocessable_entity
    rescue StandardError => error
      Rails.logger.error(
        "[Scenarios#conversation] scenario_id=#{@scenario&.id} error=#{error.class}: #{error.message}"
      )
      return render json: {code: 2, message: error.message.presence || error.to_s}, status: 500
    end
  end

  def duplicate
    scenario = Scenario.find_by(id: params[:id])
    return render json: {code: 2, message: "Scenario not found"}, status: 404 if scenario.blank?
    scenario_dup = scenario.dup
    if Scenario.find_by(name: scenario.name + " (1)",
                        chatbot_id: params[:chatbot_id]).present?
      index = 1
      loop do
        index += 1
        temp_message = Scenario.find_by(name: scenario.name + " (#{index})",
                                chatbot_id: params[:chatbot_id])
        break if temp_message.blank?
      end
      scenario_dup.name = scenario.name + " (#{index})"
    else
      scenario_dup.name = scenario.name + " (1)"
    end
    ActiveRecord::Base.transaction do
      scenario_dup.save!
    rescue StandardError => error
      Rails.logger.debug(error)
      return render json: {code: 2, message: error}, status: 500
    end
    render json: {code: 1, data: scenario}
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
    conversation = parse_scenario_conversation(scenario.conversation)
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
      cart_system: client&.cart_system,
      order_execution_mode: scenario.resolved_order_execution_mode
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

  def scenario_params
    params.require(:scenario).permit(:name, :scenario_type)
  end

  def client_for_chatbot(chatbot)
    return nil if chatbot&.user_id.blank?

    User.find_by(id: chatbot.user_id)&.client
  end

  def merged_extra_config(client, scenario)
    scenario.merged_extra_config_with(client)
  end

  def assign_subsc_store_extra_config
    return unless params.key?(:extra_config) || params.key?("extra_config")

    incoming = params[:extra_config]
    incoming = incoming.to_unsafe_h if incoming.respond_to?(:to_unsafe_h)
    return unless incoming.respond_to?(:[])

    subsc = incoming["subsc_store"] || incoming[:subsc_store]
    return if subsc.nil?

    hash = @scenario.extra_config_hash
    hash = hash.respond_to?(:stringify_keys) ? hash.stringify_keys : {}
    subsc_hash = subsc.respond_to?(:to_unsafe_h) ? subsc.to_unsafe_h : subsc
    hash["subsc_store"] = subsc_hash.as_json
    @scenario.extra_config_hash = hash
  end

  def build_tamago_repeat_config
    if @scenario.tamago_repeat_config.nil?
      @scenario.build_tamago_repeat_config
    end

    @scenario.tamago_repeat_config.tamago_landing_page_url = params[:landing_page_product_url] if params[:landing_page_product_url].present?
    @scenario.tamago_repeat_config.add_to_cart_button_selector = params[:add_to_cart_button_selector] if params[:add_to_cart_button_selector].present?
    @scenario.tamago_repeat_config.email_confirm_field = params[:email_confirm_field] if params[:email_confirm_field].present?
    @scenario.tamago_repeat_config.name_kana_field = params[:name_kana_field] if params[:name_kana_field].present?
    @scenario.tamago_repeat_config.save!
  end

  def parse_scenario_conversation(raw)
    return {} if raw.blank?
    return raw if raw.is_a?(Hash) || raw.is_a?(Array)

    JSON.parse(raw)
  rescue JSON::ParserError
    {}
  end

  def check_chatbot_present
    @chatbot = Chatbot.find_by(id: params[:chatbot_id])
    return render json: {code: 2, message: "Chatbot not found"} if @chatbot.blank?
    return if current_user.admin_deel?
    user_chatbot = UserChatbot.find_by(user_id: current_user.id, chatbot_id: params[:chatbot_id])
    return render json: {code: 2, message: "No permission"} if (user_chatbot.blank? || user_chatbot.reader?)
  end
end
