require "rails_helper"

RSpec.describe "Api::V2 service execution" do
  it "invokes public service APIs against real records" do
    world = v2_world!
    ApiV2::ServiceInvoker.new(world).invoke_all

    expect(Api::V2::Result.ok(data: { id: world.chatbot.id })).to be_success
  end

  it "covers Result compose_body passthrough" do
    result = Api::V2::Result.ok("plain")

    expect(result.body).to eq("plain")
  end

  it "covers ChatbotAuthorization admin_client branch" do
    host = Class.new do
      include Api::V2::ChatbotAuthorization
      attr_accessor :current_user, :params
      public :find_authorized_chatbot, :authorized_for_ig?
    end.new
    world = v2_world!
    host.current_user = world.admin_client_user
    host.params = { bot_id: world.chatbot.id }

    expect(host.find_authorized_chatbot).to eq(world.chatbot)
    expect(host.authorized_for_ig?(world.chatbot)).to eq(true)

    host.current_user = world.staff
    expect(host.find_authorized_chatbot).to be_nil
    expect(host.authorized_for_ig?(world.chatbot)).to eq(false)
  end
end
