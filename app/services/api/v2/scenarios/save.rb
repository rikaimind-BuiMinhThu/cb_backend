module Api
  module V2
    module Scenarios
      class Save
        include ::Api::V2::Concerns::ScenarioContentPersistence

        def self.call(action:, params:, chatbot: nil, scenario_attributes: nil, scenario_id: nil)
          svc = new(params: params, chatbot: chatbot)
          case action.to_sym
          when :create
            svc.create(scenario_attributes: scenario_attributes)
          when :update
            svc.update(scenario_id: scenario_id, scenario_attributes: scenario_attributes)
          when :conversation
            svc.conversation(scenario_id: scenario_id)
          when :destroy
            svc.destroy(scenario_id: scenario_id)
          else
            ::Api::V2::Result.bad_request(message: I18n.t("api.v2.messages.unknown_action"))
          end
        end

        def initialize(params:, chatbot: nil)
          @params = params
          @chatbot = chatbot
          @scenario = nil
        end

        def self.parse_scenario_conversation(raw)
          return {} if raw.blank?
          return raw if raw.is_a?(Hash) || raw.is_a?(Array)

          JSON.parse(raw)
        rescue JSON::ParserError
          {}
        end

        def self.merged_extra_config(client, scenario)
          scenario.merged_extra_config_with(client)
        end

        def create(scenario_attributes:)
          scenario = Scenario.new(scenario_attributes)
          scenario.chatbot_id = @params[:chatbot_id]
          scenario.scenario_type = @params[:scenario_type] || "payment" if scenario.scenario_type.blank?

          template = nil
          if @params[:template_id].present?
            template = ScenarioTemplate.find_by(id: @params[:template_id])
            return ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.template_not_found")) if template.blank?

            template.apply_to!(scenario)
          end

          ActiveRecord::Base.transaction do
            scenario.save!
            template.provision_variables_for!(scenario) if template.present?
          end
          ::Api::V2::Result.ok(data: scenario)
        rescue StandardError => error
          Rails.logger.debug(error)
          ::Api::V2::Result.new(body: { message: error.to_s }, status: :internal_server_error)
        end

        def update(scenario_id:, scenario_attributes:)
          scenario = Scenario.find_by(id: scenario_id)
          return ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.scenario_not_found")) if scenario.blank?

          ActiveRecord::Base.transaction do
            scenario.update!(scenario_attributes)
          end
          ::Api::V2::Result.ok(data: scenario)
        rescue StandardError => error
          Rails.logger.debug(error)
          ::Api::V2::Result.new(body: { message: error.to_s }, status: :internal_server_error)
        end

        def destroy(scenario_id:)
          scenario = Scenario.find_by(id: scenario_id)
          return ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.scenario_not_found")) if scenario.blank?

          ActiveRecord::Base.transaction do
            scenario.destroy!
          end
          ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success"))
        rescue StandardError => error
          Rails.logger.error(
            "[::Api::V2::Scenarios::Save#destroy] scenario_id=#{scenario_id} error=#{error.class}: #{error.message}"
          )
          ::Api::V2::Result.new(body: { message: error.to_s }, status: :internal_server_error)
        end

        def conversation(scenario_id:)
          @scenario = Scenario.find_by(id: scenario_id)
          return ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.scenario_not_found")) if @scenario.blank?

          client = @chatbot.user.client
          ActiveRecord::Base.transaction do
            build_tamago_repeat_config if client.respond_to?(:tamago_repeat)
            if @params["landing_page_product_url"].present?
              @scenario.landing_page_product_url = @params["landing_page_product_url"]
            else
              @scenario.landing_page_product_url = @params["landing_page_product_url"]
            end
            @scenario.conversation = JSON.generate(@params[:conversation].as_json) if @params[:conversation].present?
            @scenario.name = @params[:scenario_name]
            @scenario.scenario_type = @params[:scenario_type] if @params[:scenario_type].present?
            if @scenario.shopify_payment_merchandise_context?
              if @params.key?(:merchandise_id) || @params.key?("merchandise_id")
                merch_param = @params[:merchandise_id].to_s.strip
                @scenario.merchandise_id =
                  if merch_param.blank?
                    nil
                  elsif merch_param.start_with?("gid://shopify/ProductVariant/")
                    merch_param
                  else
                    "gid://shopify/ProductVariant/#{merch_param}"
                  end
              end
              @scenario.is_used_crosssell = @params[:is_used_crosssell]
              if @scenario.is_used_crosssell && (@params.key?(:product_id_cross_sell) || @params.key?("product_id_cross_sell"))
                cross_param = @params[:product_id_cross_sell].to_s.strip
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
            ::Api::V2::Lexica::ScenarioAssigner.call(scenario: @scenario, client: client, params: @params)
            @scenario.is_use_only_regular_order = @params[:is_use_only_regular_order]
            apply_execution_policy!(@scenario)
            @scenario.is_used_custom_css = @params[:is_used_custom_css]
            @scenario.custom_css_content = @params[:custom_css_content]
            @scenario.is_used_thanks_message = @params[:is_used_thanks_message]
            @scenario.thanks_message_html = @params[:thanks_message_html]
            @scenario.is_used_err_msg_by_js = @params[:is_used_err_msg_by_js]
            @scenario.err_msg_js_code = @params[:err_msg_js_code]
            @scenario.err_msg_setting_mode = @params[:err_msg_setting_mode] if @params.key?(:err_msg_setting_mode)
            @scenario.err_msg_field_selectors = @params[:err_msg_field_selectors]
            @scenario.err_msg_form_selectors = @params[:err_msg_form_selectors]
            @scenario.launch_button_selectors = @params[:launch_button_selectors]
            @scenario.is_used_custom_js_code = @params[:is_used_custom_js_code]
            @scenario.head_custom_js_code = @params[:head_custom_js_code]
            @scenario.top_body_custom_js_code = @params[:top_body_custom_js_code]
            @scenario.bottom_body_custom_js_code = @params[:bottom_body_custom_js_code]
            @scenario.is_used_html_ugc = @params[:is_used_html_ugc]
            @scenario.is_ugc_instagram = @params[:is_ugc_instagram]
            @scenario.is_ugc_tiktok = @params[:is_ugc_tiktok]
            @scenario.is_ugc_review = @params[:is_ugc_review]
            @scenario.ugc_env = @params[:ugc_env].presence || "staging"
            @scenario.html_ugc_config_content = @params[:html_ugc_config_content]
            @scenario.timer_config = JSON.generate(@params[:timer_config].as_json) if @params[:timer_config].present?
            @scenario.is_used_message_loaded_past = @params[:is_used_message_loaded_past]
            @scenario.use_fullwidth_chatbot_mobile = @params[:use_fullwidth_chatbot_mobile]
            @scenario.is_clear_landing_page_session = @params[:is_clear_landing_page_session]
            apply_extra_config!(@scenario)
            if @params.key?(:subsc_store_api_configuration_id) || @params.key?("subsc_store_api_configuration_id")
              config_id = @params[:subsc_store_api_configuration_id]
              @scenario.subsc_store_api_configuration_id = config_id.present? ? config_id : nil
            end
            assign_subsc_store_extra_config
            unless @scenario.subsc_store_product_config_complete?
              return ::Api::V2::Result.unprocessable(
                message: I18n.t("api.v2.messages.subsc_store_product_or_course_required")
              )
            end
            @scenario.save!
          end
          ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success"), data: conversation_payload)
        rescue ::Api::V2::ParamSecurity::Error => error
          Rails.logger.error(
            "[Scenarios#conversation] scenario_id=#{@scenario&.id} error=#{error.code}: #{error.message}"
          )
          ::Api::V2::Result.unprocessable(message: error.message)
        rescue ActiveRecord::RecordInvalid => error
          Rails.logger.error(
            "[Scenarios#conversation] scenario_id=#{@scenario&.id} validation=#{error.record.errors.full_messages.join(', ')}"
          )
          ::Api::V2::Result.unprocessable(
            message: error.record.errors.full_messages.join(", "),
            errors: error.record.errors.full_messages
          )
        rescue StandardError => error
          Rails.logger.error(
            "[Scenarios#conversation] scenario_id=#{@scenario&.id} error=#{error.class}: #{error.message}"
          )
          ::Api::V2::Result.new(
            body: { message: error.message.presence || error.to_s },
            status: :internal_server_error
          )
        end

        private

        def params
          @params
        end

        def assign_subsc_store_extra_config
          return unless @params.key?(:extra_config) || @params.key?("extra_config")

          incoming = @params[:extra_config]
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
          @scenario.build_tamago_repeat_config if @scenario.tamago_repeat_config.nil?

          tamago = @scenario.tamago_repeat_config
          tamago.tamago_landing_page_url = @params[:landing_page_product_url] if @params[:landing_page_product_url].present?
          tamago.add_to_cart_button_selector = @params[:add_to_cart_button_selector] if @params[:add_to_cart_button_selector].present?
          tamago.email_confirm_field = @params[:email_confirm_field] if @params[:email_confirm_field].present?
          tamago.name_kana_field = @params[:name_kana_field] if @params[:name_kana_field].present?
          tamago.save!
        end

        def conversation_payload
          data = {
            scenario_name: @scenario.name,
            scenario_type: @scenario.scenario_type || "payment",
            isUseOnlyRegularOrder: @scenario.is_use_only_regular_order,
            isUseFukushashiki: @scenario.is_used_fukushashiki,
            execution_policy: @scenario.execution_policy,
            custom_css_content: @scenario.custom_css_content,
            is_used_custom_css: @scenario.is_used_custom_css,
            is_used_thanks_message: @scenario.is_used_thanks_message,
            thanks_message_html: @scenario.thanks_message_html,
            is_used_err_msg_by_js: @scenario.is_used_err_msg_by_js,
            err_msg_js_code: @scenario.err_msg_js_code,
            err_msg_setting_mode: @scenario.err_msg_setting_mode,
            err_msg_field_selectors: @scenario.err_msg_field_selectors,
            err_msg_form_selectors: @scenario.err_msg_form_selectors,
            launch_button_selectors: @scenario.launch_button_selectors,
            is_used_custom_js_code: @scenario.is_used_custom_js_code,
            head_custom_js_code: @scenario.head_custom_js_code,
            top_body_custom_js_code: @scenario.top_body_custom_js_code,
            bottom_body_custom_js_code: @scenario.bottom_body_custom_js_code,
            is_used_html_ugc: @scenario.is_used_html_ugc,
            is_ugc_instagram: @scenario.is_ugc_instagram,
            is_ugc_tiktok: @scenario.is_ugc_tiktok,
            is_ugc_review: @scenario.is_ugc_review,
            html_ugc_config_content: @scenario.html_ugc_config_content,
            tamagoLandingPageUrl: @scenario.tamago_repeat_config&.tamago_landing_page_url,
            merchandise_id: @scenario.merchandise_id_for_api,
            is_used_message_loaded_past: @scenario.is_used_message_loaded_past,
            use_fullwidth_chatbot_mobile: @scenario.use_fullwidth_chatbot_mobile,
            is_used_crosssell: @scenario.is_used_crosssell,
            product_id_cross_sell: @scenario.product_id_cross_sell_for_api,
            is_clear_landing_page_session: @scenario.is_clear_landing_page_session
          }
          data[:timer_config] = JSON.parse(@scenario.timer_config) if @scenario.timer_config.present?
          data[:conversation] = JSON.parse(@scenario.conversation) if @scenario.conversation.present?
          data
        end
      end
    end
  end
end