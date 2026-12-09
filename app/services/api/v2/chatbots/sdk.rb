module Api
  module V2
    module Chatbots
      class Sdk
        def get_design_settings(chatbot_id:)
          chatbot = Chatbot.find_by(id: chatbot_id)
          return Api::V2::Result.new(body: { code: 2, message: "Chatbot not found" }, status: :ok) if chatbot.blank?

          design_settings = chatbot.design_settings ? JSON.parse(chatbot.design_settings) : ""
          Api::V2::Result.ok({
            code: 1,
            data: {
              design_settings: design_settings,
              title: chatbot.title,
              subtitle: chatbot.subtitle,
              icon: chatbot.icon,
              main_color: chatbot.main_color
            }
          })
        end

        def update_design_settings(chatbot_id:, design_settings:)
          chatbot = Chatbot.find_by(id: chatbot_id)
          return Api::V2::Result.new(body: { code: 2, message: "Chatbot not found" }, status: :ok) if chatbot.blank?

          ActiveRecord::Base.transaction do
            chatbot.update!(design_settings: JSON.generate(design_settings.as_json)) if design_settings.present?
          end
          Api::V2::Result.ok({ code: 1, message: "Success" })
        rescue StandardError => error
          Rails.logger.error("[Api::V2::Chatbots::Sdk#update_design_settings] #{error.class}: #{error.message}")
          Api::V2::Result.new(body: { code: 2, message: error.message }, status: :ok)
        end

        def webchat_sdk(chatbot_id:)
          chatbot = Chatbot.find_by(id: chatbot_id)
          return Api::V2::Result.new(body: { code: 2, message: "Chatbot not found" }, status: :ok) if chatbot.blank?

          scenario = Scenario.find_by(id: chatbot.scenario_selected)
          return Api::V2::Result.new(body: { code: 2, message: "Scenario not found" }, status: :ok) if scenario.blank?

          scenario_conversation = scenario.conversation

          variables = Variable.select(:variable_name, :default_value)
                              .where(chatbot_id: scenario.chatbot_id)
                              .where(variable_name: scenario_conversation.scan(/\{\{(.*?)\}\}/).flatten) if scenario_conversation.present?

          all_variables = Variable.select(:variable_name, :default_value)
                                  .where(chatbot_id: scenario.chatbot_id)

          chatbot = Chatbot.select(:id, :main_color, :icon, :title, :subtitle, :withdrawal_prevention_status,
                                   :withdrawal_prevention_link_url, :withdrawal_prevention_image_url, :design_settings,
                                   :chat_body_version)
                           .find_by(id: scenario.chatbot_id)

          Api::V2::Result.ok({
            code: 1,
            data: {
              id: scenario.id,
              name: scenario.name,
              chatbot_id: scenario.chatbot_id,
              conversation: scenario_conversation ? JSON.parse(scenario_conversation) : "",
              created_at: scenario.created_at,
              updated_at: scenario.updated_at
            },
            variables: variables ? variables : "",
            chatbot: {
              id: chatbot.id,
              main_color: chatbot.main_color,
              icon: chatbot.icon,
              title: chatbot.title,
              subtitle: chatbot.subtitle,
              withdrawal_prevention_status: chatbot.withdrawal_prevention_status,
              withdrawal_prevention_link_url: chatbot.withdrawal_prevention_link_url,
              withdrawal_prevention_image_url: chatbot.withdrawal_prevention_image_url,
              chat_body_version: chatbot.chat_body_version
            },
            all_variables: all_variables,
            design_settings: chatbot.design_settings ? JSON.parse(chatbot.design_settings) : ""
          })
        end
      end
    end
  end
end