require "rails_helper"

RSpec.describe "Api::V2 scenario conversation runtime dependencies", type: :request do
  let(:world) { v2_world! }
  let(:headers) { v2_auth_headers(world.admin) }

  it "loads production conversation dependencies and saves without a 500" do
    expect(Api::V2::Lexica::ScenarioAssigner.method(:call).source_location.first)
      .to end_with("app/services/lexica/scenario_assigner.rb")
    expect(Client.reflect_on_association(:subsc_store_api_configurations)&.macro).to eq(:has_many)
    expect(Scenario.instance_method(:subsc_store_product_config_complete?).source_location.first)
      .to include("/app/")

    get "/api/v2/managements/chatbots/#{world.chatbot.id}/scenarios/#{world.scenario.id}/conversation",
        headers: headers
    expect(response).to have_http_status(:ok)

    post "/api/v2/managements/chatbots/#{world.chatbot.id}/scenarios/#{world.scenario.id}/conversation",
         params: {
           scenario_name: world.scenario.name,
           conversation: { messages: [] },
           execution_policy: "fukushashiki",
           is_use_only_regular_order: false,
           is_used_custom_css: false,
           is_used_thanks_message: false,
           is_used_err_msg_by_js: false,
           is_used_custom_js_code: false,
           is_used_html_ugc: false,
           is_ugc_instagram: false,
           is_ugc_tiktok: false,
           is_ugc_review: false,
           is_used_message_loaded_past: false,
           use_fullwidth_chatbot_mobile: false,
           is_used_crosssell: false,
           is_clear_landing_page_session: false,
           param_security: { mode: "encrypt", algorithm: "aes-256-gcm", key: "local-test-key" }
         },
         headers: headers,
         as: :json

    expect(response).not_to have_http_status(:internal_server_error)
    expect(response).to have_http_status(:ok)
  end
end
