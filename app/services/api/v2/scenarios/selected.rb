module Api
  module V2
    module Scenarios
      class Selected
        def self.call(chatbot_id:)
          new(chatbot_id: chatbot_id).call
        end

        def initialize(chatbot_id:)
          @chatbot_id = chatbot_id
        end

        def call
          bot = Chatbot.find_by(id: @chatbot_id)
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
      end
    end
  end
end
