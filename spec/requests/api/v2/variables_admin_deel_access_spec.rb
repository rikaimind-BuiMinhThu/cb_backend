require "rails_helper"

RSpec.describe "Api::V2 chatbot variables access for deel admin", type: :request do
  let(:world) { v2_world! }
  let(:headers) { v2_auth_headers(world.admin) }

  it "lets a deel admin list variables without a UserChatbot row" do
    UserChatbot.where(user_id: world.admin.id, chatbot_id: world.chatbot.id).delete_all

    get "/api/v2/managements/chatbots/#{world.chatbot.id}/variables",
        params: { page: "all" },
        headers: headers

    expect(response).to have_http_status(:ok)
  end
end
