require "rails_helper"

RSpec.describe "Api::V2::Managements::ChatLog", type: :request do
  describe "GET /api/v2/managements/chat_log/:bot_id/list" do
    it "returns forbidden without a code key for non-admin" do
      stub_v2_auth!(admin_deel: false, admin_client: false)

      get "/api/v2/managements/chat_log/1/list"

      expect(response).to have_http_status(:forbidden)
      expect(json_body["message"]).to be_present
      expect_no_code_key!
    end

    it "returns ok without a code key when Index succeeds for admin" do
      stub_v2_auth!(admin_deel: true)
      allow(Api::V2::ChatLogs::Index).to receive(:call).and_return(
        Api::V2::Result.ok(scenarios: [], chats: [])
      )

      get "/api/v2/managements/chat_log/1/list"

      expect(response).to have_http_status(:ok)
      expect_no_code_key!
    end
  end

  describe "GET /api/v2/managements/chat_log/:sc_id/:user_id" do
    it "returns ok without a code key when Show succeeds for admin" do
      stub_v2_auth!(admin_deel: true)
      allow(Api::V2::ChatLogs::Show).to receive(:call).and_return(
        Api::V2::Result.ok(conversations: [], tracking: {})
      )

      get "/api/v2/managements/chat_log/1/2"

      expect(response).to have_http_status(:ok)
      expect_no_code_key!
    end
  end

  describe "GET /api/v2/managements/chat_log/statistic" do
    it "returns ok without a code key when Statistic succeeds" do
      stub_v2_auth!(admin_deel: true)
      allow(Api::V2::ChatLogs::Statistic).to receive(:call).and_return(
        Api::V2::Result.ok(statistic: [], overall: {})
      )

      get "/api/v2/managements/chat_log/statistic"

      expect(response).to have_http_status(:ok)
      expect_no_code_key!
    end
  end
end
