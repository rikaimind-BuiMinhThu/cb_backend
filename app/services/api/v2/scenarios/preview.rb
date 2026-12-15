module Api
  module V2
    module Scenarios
      class Preview
        SCAN_REGEX = /\{\{(.*?)\}\}/

        def self.call(scenario_id:)
          new.call(scenario_id: scenario_id)
        end

        def call(scenario_id:)
          scenario = Scenario.find_by(id: scenario_id)
          return ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.scenario_not_found")) if scenario.blank?

          scenario_conversation = scenario.conversation
          variables = Variable.select(:variable_name, :default_value)
                              .where(chatbot_id: scenario.chatbot_id)
                              .where(variable_name: scenario_conversation.scan(SCAN_REGEX).flatten) if scenario_conversation.present?

          all_variables = Variable.select(:variable_name, :default_value)
                                  .where(chatbot_id: scenario.chatbot_id)

          chatbot = Chatbot.select(
            :id, :main_color, :main_color_other, :icon, :opening_bot_icon, :closing_bot_icon, :title, :subtitle,
            :withdrawal_prevention_status, :withdrawal_prevention_link_url, :withdrawal_prevention_image_url,
            :design_settings, :user_id, :design_type
          ).find_by(id: scenario.chatbot_id)

          client = client_for_chatbot(chatbot)
          client_cart_system = client&.cart_system

          ::Api::V2::Result.ok(
            {
              data: {
                id: scenario.id,
                name: scenario.name,
                chatbot_id: scenario.chatbot_id,
                scenario_type: scenario.scenario_type || "payment",
                merchandise_id: scenario.merchandise_id_for_api,
                is_used_crosssell: scenario.is_used_crosssell,
                product_id_cross_sell: scenario.product_id_cross_sell_for_api,
                is_clear_landing_page_session: scenario.is_clear_landing_page_session,
                extra_config: Save.merged_extra_config(client, scenario),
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
                ugc_env: scenario.ugc_env.presence || "staging",
                html_ugc_config_content: scenario.html_ugc_config_content,
                client_cart_system: client_cart_system,
                order_result_mode: scenario.order_result_mode.presence || "wait",
                execution_policy: scenario.execution_policy,
                is_used_message_loaded_past: scenario.is_used_message_loaded_past,
                opening_bot_icon: chatbot.opening_bot_icon,
                closing_bot_icon: chatbot.closing_bot_icon,
                use_fullwidth_chatbot_mobile: scenario.use_fullwidth_chatbot_mobile,
                tag_firing: scenario.extra_config_hash["tag_firing"] || {},
                param_security: ::Api::V2::ParamSecurity.config_for(scenario)
              },
              all_variables: all_variables,
              design_settings: chatbot.design_settings ? JSON.parse(chatbot.design_settings) : ""
            }
          )
        end

        private

        def client_for_chatbot(chatbot)
          return nil if chatbot&.user_id.blank?

          User.find_by(id: chatbot.user_id)&.client
        end
      end
    end
  end
end