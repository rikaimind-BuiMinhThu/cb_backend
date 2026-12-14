require "rails_helper"

RSpec.describe "Api::V2 user_chatbots access for deel admin", type: :request do
  let(:world) { v2_world! }
  let(:headers) { v2_auth_headers(world.admin) }

  it "lets a deel admin list sub-users without a UserChatbot row" do
    UserChatbot.where(user_id: world.admin.id, chatbot_id: world.chatbot.id).delete_all

    get "/api/v2/managements/user_chatbots",
        params: { chatbot_id: world.chatbot.id },
        headers: headers

    expect(response).to have_http_status(:ok)
  end

  it "lets a deel admin invite a sub-user without a UserChatbot row" do
    UserChatbot.where(user_id: world.admin.id, chatbot_id: world.chatbot.id).delete_all

    post "/api/v2/managements/user_chatbots",
         params: {
           user_chatbot: {
             chatbot_id: world.chatbot.id,
             email: world.staff.email,
             role: "reader"
           }
         },
         headers: headers,
         as: :json

    expect(response).to have_http_status(:ok)
    expect(UserChatbot.find_by(user: world.staff, chatbot: world.chatbot)).to be_present
  end

  it "still forbids a client who is not a member of the chatbot" do
    get "/api/v2/managements/user_chatbots",
        params: { chatbot_id: world.chatbot.id },
        headers: v2_auth_headers(world.staff)

    expect(response).to have_http_status(:forbidden)
  end
end
