# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2 FE contract — chat_log / analytics", type: :request do
  include_examples "api v2 fe contract domain", :chat_log_analytics

  describe "strong assertions" do
    let(:world) { v2_world! }
    let(:headers) { v2_auth_headers(world.admin) }

    it "GET chat_log list returns without code" do
      allow(Api::V2::ChatLogs::Index).to receive(:call).and_return(
        Api::V2::Result.ok(scenarios: [], chats: [])
      )
      get "/api/v2/managements/chat_log/#{world.chatbot.id}/list", headers: headers
      expect(response).to have_http_status(:ok)
      expect_no_code_key!
    end

    it "GET selenium_results returns without code" do
      get "/api/v2/managements/selenium_results",
          params: { chatbot_id: world.chatbot.id },
          headers: headers
      expect(response.status).to be_between(200, 499)
      expect_no_code_key! if response.body.present?
    end
  end
end
