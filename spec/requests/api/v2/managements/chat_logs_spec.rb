require "rails_helper"

RSpec.describe "Api::V2::Managements::ChatLog", type: :request do
  describe "GET /api/v2/managements/chat_log" do
    it "returns forbidden without permission when unauthenticated gate fails via service path" do
      # ApplicationController auth may redirect/401; we stub current_user as a non-admin
      user = instance_double(User, admin_deel?: false, admin_client?: false, role: "staff")
      allow_any_instance_of(ApplicationController).to receive(:current_user).and_return(user)
      allow_any_instance_of(ApplicationController).to receive(:authenticate_user!).and_return(true)
      allow_any_instance_of(ApplicationController).to receive(:permision).and_return(true)

      get "/api/v2/managements/chat_log/1/list"

      expect(response).to have_http_status(:forbidden)
      body = JSON.parse(response.body)
      expect(body["message"]).to be_present
      expect(body).not_to have_key("code")
    end
  end
end
