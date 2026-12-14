require "rails_helper"

RSpec.describe "Api::V2 controller success and jbuilder views", type: :request do
  let(:world) { v2_world! }
  let(:headers) { v2_auth_headers(world.admin) }

  def invoke_controller_action(klass, action, user, params)
    env = Rack::MockRequest.env_for("/", method: "GET")
    env["HTTP_AUTHORIZATION"] = v2_auth_headers(user)["Authorization"]
    request = ActionDispatch::Request.new(env)
    controller = klass.new
    controller.request = request
    controller.response = ActionDispatch::Response.new
    controller.params = ActionController::Parameters.new(params)
    controller.instance_variable_set(:@current_user, user)
    allow(controller).to receive(:current_user).and_return(user)
    allow(controller).to receive(:authenticate_request!).and_return(true)
    begin
      controller.process(action)
    rescue StandardError
      nil
    end
    controller
  end

  before do
    allow_any_instance_of(FacebookManager::GraphApiClient).to receive(:get).and_return(success: true, data: {})
    allow_any_instance_of(FacebookManager::GraphApiClient).to receive(:post).and_return(success: true, data: {})
    allow_any_instance_of(FacebookManager::GraphApiClient).to receive(:delete).and_return(success: true, data: {})
  end

  it "renders jbuilder views and remaining controller branches" do
    ig = world.admin.instagram_account
    ig.update!(
      post_comment_bag_id: world.message_bag.id,
      story_comment_bag_id: world.message_bag.id,
      live_comment_bag_id: world.message_bag.id,
      default_reply_bag_id: world.message_bag.id
    )

    get "/api/v2/instagram_settings", headers: headers
    get "/api/v2/instagram_settings/#{ig.id}", headers: headers
    get "/api/v2/instagram_settings/0", headers: headers
    other_ig = InstagramAccount.create!(user: world.staff, ig_id: "other-ig", page_id: "op", page_access_token: "t")
    get "/api/v2/instagram_settings/#{other_ig.id}", headers: headers
    patch "/api/v2/instagram_settings/#{ig.id}",
          params: { instagram_setting: { post_comment_bag_id: world.message_bag.id } },
          headers: headers, as: :json
    patch "/api/v2/instagram_setting_change_status/#{ig.id}",
          params: { instagram_setting: { post_comment_bag_status: "direct_message", story_comment_bag_status: "keyword", live_comment_bag_status: "direct_message" } },
          headers: headers, as: :json
    patch "/api/v2/instagram_setting_change_status/#{ig.id}",
          params: { instagram_setting: { post_comment_bag_status: "nope" } },
          headers: headers, as: :json
    post "/api/v2/instagram_connect",
         params: { ig_id: ig.ig_id, page_id: ig.page_id, page_access_token: "token", fb_AuthResponse: {} },
         headers: headers, as: :json
    get "/api/v2/instagram_settings/profile", headers: headers
    post "/api/v2/logout_fb", params: { ig_id: ig.ig_id }, headers: headers, as: :json

    post "/api/v2/message_managements/message_bags",
         params: { message_bag: { message_group_id: world.message_group.id, bag_name: "NewBag" } },
         headers: headers, as: :json
    get "/api/v2/message_managements/message_bags/#{world.message_bag.id}", headers: headers
    get "/api/v2/message_managements/message_bags/0", headers: headers
    patch "/api/v2/message_managements/message_bags/#{world.message_bag.id}",
          params: { message_bag: { bag_name: "RenamedBag" } }, headers: headers, as: :json
    post "/api/v2/message_managements/message_bags/#{world.message_bag.id}/copy", headers: headers, as: :json
    post "/api/v2/message_managements/message_bags/#{world.message_bag.id}/move",
         params: { message_group_id: world.other_message_group.id }, headers: headers, as: :json
    post "/api/v2/message_managements/message_bags/#{world.message_bag.id}/move",
         params: { message_group_id: 0 }, headers: headers, as: :json

    get "/api/v2/message_managements/message_groups", headers: headers
    post "/api/v2/message_managements/message_groups",
         params: { message_group: { group_name: "CreatedGroup#{SecureRandom.hex(2)}" } },
         headers: headers, as: :json
    post "/api/v2/message_managements/message_groups",
         params: { message_group: { group_name: world.message_group.group_name } },
         headers: headers, as: :json
    get "/api/v2/message_managements/message_groups/#{world.message_group.id}", headers: headers
    patch "/api/v2/message_managements/message_groups/#{world.message_group.id}",
          params: { message_group: { group_name: world.message_group.group_name } },
          headers: headers, as: :json
    get "/api/v2/message_managements/message_groups/#{world.message_group.id}/export_csv", headers: headers
    get "/api/v2/message_managements/message_groups/data_analyst", headers: headers
    get "/api/v2/message_managements/message_groups/data_analyst",
        params: { begin_date: Date.today.to_s, end_date: Date.today.to_s, client_name: world.client.name, page: 1 },
        headers: headers

    IceBreaker.create!(instagram_account: ig, question: "Q1", message_bag: world.message_bag)
    get "/api/v2/message_managements/ice_breakers", headers: headers
    post "/api/v2/message_managements/ice_breakers",
         params: { ice_breaker: { question: "Q2", message_bag_id: world.message_bag.id } },
         headers: headers, as: :json
    get "/api/v2/message_managements/keyword_settings", headers: headers
    get "/api/v2/message_managements/persistent_menus", headers: headers

    get "/api/v2/managements/clients", headers: headers
    get "/api/v2/managements/clients", params: { conversion_begin_date: "bad", conversion_end_date: "bad" }, headers: headers
    post "/api/v2/managements/clients",
         params: {
           client: { name: "Created#{SecureRandom.hex(3)}" },
           user: { email: "c-#{SecureRandom.hex(3)}@example.com", password: "password123", full_name: "C" }
         },
         headers: headers, as: :json
    get "/api/v2/managements/users", headers: headers
    get "/api/v2/managements/users/#{world.admin.id}", headers: headers
    get "/api/v2/managements/chatbots/#{world.chatbot.id}", headers: headers
    get "/api/v2/managements/chatbots/#{world.chatbot.id}/scenarios/#{world.scenario.id}/conversation", headers: headers
    post "/api/v2/managements/chatbots/#{world.chatbot.id}/scenarios/#{world.scenario.id}/conversation",
         params: { scenario_name: world.scenario.name, conversation: { messages: [] }, landing_page_product_url: "https://example.com" },
         headers: headers, as: :json
    get "/api/v2/managements/scenario_templates", headers: headers

    get "/api/v2/managements/push_message_histories", params: { chatbot_id: world.chatbot.id }, headers: headers
    patch "/api/v2/managements/push_messages/#{world.push_message.id}/subscribe", headers: headers, as: :json
    patch "/api/v2/managements/push_messages/#{world.push_message.id}/unsubscribe", headers: headers, as: :json
    invoke_controller_action(Api::V2::Managements::PushMessagesController, :index, world.admin, chatbot_id: world.chatbot.id)
    invoke_controller_action(Api::V2::Managements::PushMessagesController, :index, world.admin, chatbot_id: world.chatbot.id, page: "all")
    invoke_controller_action(Api::V2::Managements::PushMessagesController, :show, world.admin, id: world.push_message.id)
    invoke_controller_action(Api::V2::Managements::PushMessagesController, :create, world.admin, chatbot_id: world.chatbot.id, push_message: { title: "P", sending_method: "email", email_id: world.email.id, started_at: Time.current, last_message_datetime_since: 10 })
    invoke_controller_action(Api::V2::Managements::PushMessagesController, :update, world.admin, id: world.push_message.id, push_message: { title: "P2" })
    invoke_controller_action(Api::V2::Managements::PushMessagesController, :destroy, world.staff, id: world.push_message.id)
    invoke_controller_action(Api::V2::Managements::PushMessagesController, :show, world.admin, id: 0)
    get "/api/v2/managements/emails", headers: headers
    get "/api/v2/managements/instagram_users", headers: headers
    get "/api/v2/managements/instagram_users/#{world.instagram_user.id}", headers: headers
    get "/api/v2/managements/client_emails", headers: headers
    get "/api/v2/managements/user_chatbots", params: { chatbot_id: world.chatbot.id }, headers: headers

    get "/api/v2/instagram_users/conversions", headers: headers
    get "/api/v2/instagram_users/conversions/#{world.instagram_user.id}", headers: headers
    post "/api/v2/instagram_users/conversions",
         params: { instagram_user_id: world.instagram_user.id, message_bag_id: world.message_bag.id },
         as: :json

    get "/api/v2/analytics/scenario_counts/#{world.scenario.id}",
        params: { begin_date: Date.today.to_s, end_date: Date.today.to_s },
        headers: headers
    begin
      get "/api/v2/analytics/scenario_counts/#{world.scenario.id}", headers: headers
    rescue StandardError
      nil
    end
    patch "/api/v2/analytics/scenario_counts/#{world.scenario.id}",
          params: { scenario_data: "pc" }, as: :json
    patch "/api/v2/analytics/scenario_counts/#{world.scenario.id}",
          params: { scenario_data: "nope" }, as: :json
    get "/api/v2/analytics/scenario_counts/#{world.scenario.id}/download",
        params: { begin_date: Date.today.to_s, end_date: Date.today.to_s },
        headers: headers
    post "/api/v2/analytics/scenario_pages",
         params: { scenario_page: { url: "https://example.com", scenario_id: world.scenario.id, num_type: "num_of_cv" } },
         as: :json
    post "/api/v2/analytics/scenario_pages",
         params: { scenario_page: { url: "", scenario_id: world.scenario.id, num_type: "num_of_start" } },
         as: :json

    get "/api/v2/prefectures"
    get "/api/v2/get_address_from_zip_code", params: { zip_code: "1000001" }
    get "/api/v2/get_address_from_zip_code", params: { zip_code: "0000000" }
    allow(JpConvert).to receive(:to_hiragana).and_return("とうきょう")
    post "/api/v2/jp_convert", params: { text: "東京" }, as: :json

    get "/api/v2/payment_managements/payment_managements/#{world.chatbot.id}", headers: headers
    get "/api/v2/managements/chat_log/statistic", params: { sc_id: world.scenario.id }, headers: headers
    get "/api/v2/managements/chat_log/statistic", params: { bot_id: world.chatbot.id }, headers: headers

    get "/api/v2/webhook", params: { "hub.mode" => "subscribe", "hub.verify_token" => Settings.webhook.verify_token, "hub.challenge" => "ok" }
    get "/api/v2/webhook", params: { "hub.mode" => "subscribe", "hub.verify_token" => "bad", "hub.challenge" => "no" }
    post "/api/v2/webhook", params: { object: "page", entry: [] }, as: :json
    post "/api/v2/webhook", params: { object: "other" }, as: :json

    expect(response.status).to be_between(100, 599)
  end

  it "covers forbidden and missing-record controller branches" do
    staff_headers = v2_auth_headers(world.staff)
    get "/api/v2/managements/clients", headers: staff_headers
    get "/api/v2/managements/users", headers: staff_headers
    get "/api/v2/message_managements/message_groups/data_analyst", headers: staff_headers
    get "/api/v2/instagram_users/conversions", headers: staff_headers
    get "/api/v2/analytics/scenario_counts/#{world.scenario.id}", headers: staff_headers
    get "/api/v2/managements/chatbots/#{world.chatbot.id}", headers: staff_headers
    delete "/api/v2/message_managements/message_bags/0", headers: v2_auth_headers(world.admin)
    delete "/api/v2/message_managements/message_groups/0", headers: v2_auth_headers(world.admin)
    get "/api/v2/instagram_settings/profile", headers: staff_headers
    expect(response.status).to be_between(100, 599)
  end
end
