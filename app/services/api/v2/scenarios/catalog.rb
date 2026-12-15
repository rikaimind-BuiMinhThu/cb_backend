module Api
  module V2
    module Scenarios
      class Catalog
        def self.call(action:, **kwargs)
          case action.to_sym
          when :index
            new(chatbot: kwargs[:chatbot], params: kwargs[:params]).index
          when :show
            new(params: kwargs[:params]).show
          when :subsc_store_catalog
            new(chatbot: kwargs[:chatbot], params: kwargs[:params]).subsc_store_catalog
          when :detail
            new(params: kwargs[:params]).detail
          when :get_all
            new(params: kwargs[:params]).get_all
          when :selected
            new(params: kwargs[:params]).selected
          when :list_by_client
            new(current_user: kwargs[:current_user], params: kwargs[:params]).list_by_client
          else
            ::Api::V2::Result.bad_request(message: I18n.t("api.v2.messages.unknown_action"))
          end
        end

        def initialize(chatbot: nil, params: nil, current_user: nil)
          @chatbot = chatbot
          @params = params
          @current_user = current_user
        end

        def index
          scenarios = Scenario.where(chatbot_id: @params[:chatbot_id])
          total = scenarios.length
          scenarios = scenarios.page(@params[:page])
          ::Api::V2::Result.ok(
            data: scenarios,
            total: total,
            scenario_selected: @chatbot.scenario_selected
          )
        end

        def show
          scenario = Scenario.find_by(id: @params[:id])
          return ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.scenario_not_found")) if scenario.blank?

          ::Api::V2::Result.ok(
            data: scenario.as_json.merge("scenario_type" => scenario.scenario_type || "payment")
          )
        end

        def subsc_store_catalog
          scenario = Scenario.find_by(id: @params[:id], chatbot_id: @chatbot.id)
          return ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.scenario_not_found")) if scenario.blank?

          client = client_for_chatbot(@chatbot)
          credentials = scenario.subsc_store_api_credentials
          unless client&.subsc_store? && credentials.present?
            return ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.subsc_store_api_setting_required"))
          end

          catalog = ::Api::V2::SubscStore::Catalog.new(::Api::V2::SubscStore::HttpClient.new(credentials)).as_json
          ::Api::V2::Result.ok(data: catalog)
        rescue ::Api::V2::SubscStore::Error => error
          Rails.logger.error(
            "::Api::V2::Scenarios::Catalog#subsc_store_catalog failed id=#{@params[:id]} error=#{error.class}: #{error.message}"
          )
          ::Api::V2::Result.unprocessable(message: error.message)
        end

        def detail
          scenario = Scenario.find_by(id: @params[:id])
          return ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.scenario_not_found")) if scenario.blank?

          client = scenario.chatbot.user.client
          landing_page_product_url = if client.respond_to?(:tamago_repeat)
            scenario.tamago_repeat_config&.tamago_landing_page_url
          else
            scenario.landing_page_product_url
          end
          ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success"), data: detail_payload(scenario, client, landing_page_product_url))
        end

        def get_all
          scenarios = Scenario.select(:id, :name).where(chatbot_id: @params[:chatbot_id])
          ::Api::V2::Result.ok(data: scenarios)
        end

        def selected
          bot = Chatbot.find_by(id: @params[:chatbot_id])
          return ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.chatbot_not_found")) if bot.blank?

          scenario = Scenario.find_by(id: bot.scenario_selected)
          return ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.scenario_not_found")) if scenario.blank?

          extra = scenario.extra_config_hash
          conversation = ::Api::V2::Scenarios::Save.parse_scenario_conversation(scenario.conversation)
          messages = conversation.is_a?(Hash) ? (conversation["messages"] || []) : []
          client = bot.user&.client
          ::Api::V2::Result.ok(
            data: {
              id: scenario.id,
              name: scenario.name,
              is_clear_landing_page_session: scenario.is_clear_landing_page_session,
              messages: messages,
              allowed_lp_domains: extra["allowed_lp_domains"] || [],
              lp_integration_mode: extra["lp_integration_mode"],
              amazon_pay_config: extra["amazon_pay_config"] || {},
              tag_firing: extra["tag_firing"] || {},
              param_security: ::Api::V2::ParamSecurity.normalize(extra["param_security"])
            },
            cart_system: client&.cart_system
          )
        end

        def list_by_client
          return ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.no_permission")) unless @current_user.admin_deel?

          user_ids = User.admin_client.where(client_id: @params[:client_id]).pluck(:id)
          chatbot_ids = Chatbot.where(user_id: user_ids).pluck(:id)
          return ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.no_data")) if chatbot_ids.empty?

          scenarios = Scenario.select(:id, :name).where(chatbot_id: chatbot_ids)
          ::Api::V2::Result.ok(data: scenarios)
        end

        private

        def client_for_chatbot(chatbot)
          return nil if chatbot&.user_id.blank?

          User.find_by(id: chatbot.user_id)&.client
        end

        def detail_payload(scenario, client, landing_page_product_url)
          extra = scenario.extra_config_hash
          data = {
            cart_system: client&.cart_system,
            subsc_store_api_configuration_id: scenario.subsc_store_api_configuration_id,
            subsc_store_api_configurations: (client&.subsc_store_api_configurations&.order(:id) || []).map do |config|
              { id: config.id, name: config.name, shop_url: config.shop_url }
            end,
            extra_config: scenario.merged_extra_config_with(client),
            scenario_name: scenario.name,
            scenario_type: scenario.scenario_type || "payment",
            isUseOnlyRegularOrder: scenario.is_use_only_regular_order,
            isUseFukushashiki: scenario.is_used_fukushashiki,
            execution_policy: scenario.execution_policy,
            custom_css_content: scenario.custom_css_content,
            is_used_custom_css: scenario.is_used_custom_css,
            is_used_thanks_message: scenario.is_used_thanks_message,
            thanks_message_html: scenario.thanks_message_html,
            is_used_err_msg_by_js: scenario.is_used_err_msg_by_js,
            err_msg_js_code: scenario.err_msg_js_code,
            err_msg_setting_mode: scenario.err_msg_setting_mode,
            err_msg_field_selectors: scenario.err_msg_field_selectors,
            err_msg_form_selectors: scenario.err_msg_form_selectors,
            launch_button_selectors: scenario.launch_button_selectors,
            is_used_custom_js_code: scenario.is_used_custom_js_code,
            head_custom_js_code: scenario.head_custom_js_code,
            top_body_custom_js_code: scenario.top_body_custom_js_code,
            bottom_body_custom_js_code: scenario.bottom_body_custom_js_code,
            is_used_html_ugc: scenario.is_used_html_ugc,
            is_ugc_instagram: scenario.is_ugc_instagram,
            is_ugc_tiktok: scenario.is_ugc_tiktok,
            is_ugc_review: scenario.is_ugc_review,
            html_ugc_config_content: scenario.html_ugc_config_content,
            tamagoLandingPageUrl: landing_page_product_url,
            merchandise_id: scenario.merchandise_id_for_api,
            lexica_cart_url: scenario.lexica_cart_url,
            order_result_mode: scenario.order_result_mode.presence || "wait",
            lexica_upsell_product_url: scenario.try(:lexica_upsell_product_url),
            lexica_upsell_sku: scenario.try(:lexica_upsell_sku),
            lexica_cross_sell_product_url: scenario.try(:lexica_cross_sell_product_url),
            lexica_cross_sell_sku: scenario.try(:lexica_cross_sell_sku),
            lexica_offer_chat: scenario.try(:lexica_offer_chat),
            lexica_offer_confirm_upsell: scenario.try(:lexica_offer_confirm_upsell),
            lexica_offer_confirm_cross_sell: scenario.try(:lexica_offer_confirm_cross_sell),
            lexica_offer_thanks_upsell: scenario.try(:lexica_offer_thanks_upsell),
            lexica_offer_thanks_cross_sell: scenario.try(:lexica_offer_thanks_cross_sell),
            is_used_message_loaded_past: scenario.is_used_message_loaded_past,
            use_fullwidth_chatbot_mobile: scenario.use_fullwidth_chatbot_mobile,
            is_clear_landing_page_session: scenario.is_clear_landing_page_session,
            is_used_crosssell: scenario.is_used_crosssell,
            product_id_cross_sell: scenario.product_id_cross_sell_for_api,
            auto_logout: extra["auto_logout"],
            is_use_amazon_pay: extra["is_use_amazon_pay"],
            allowed_lp_domains: extra["allowed_lp_domains"],
            lp_integration_mode: extra["lp_integration_mode"],
            amazon_pay_config: extra["amazon_pay_config"],
            tag_firing: extra["tag_firing"],
            param_security: ::Api::V2::ParamSecurity.normalize(extra["param_security"])
          }
          data[:timer_config] = JSON.parse(scenario.timer_config) if scenario.timer_config.present?
          data[:conversation] = JSON.parse(scenario.conversation) if scenario.conversation.present?
          data
        end
      end
    end
  end
end
