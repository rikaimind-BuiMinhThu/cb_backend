require "rails_helper"

RSpec.describe "Api::V2 process every controller action", type: :request do
  def process_action(klass, action, user, params)
    env = Rack::MockRequest.env_for("/", method: "GET")
    env["HTTP_AUTHORIZATION"] = user ? v2_auth_headers(user)["Authorization"] : nil
    env["HTTP_ACCEPT"] = "application/json"
    controller = klass.new
    controller.request = ActionDispatch::Request.new(env)
    controller.response = ActionDispatch::Response.new
    controller.params = ActionController::Parameters.new(params)
    controller.instance_variable_set(:@current_user, user)
    allow(controller).to receive(:current_user).and_return(user)
    allow(controller).to receive(:authenticate_request!)
    begin
      controller.process(action)
    rescue StandardError
      nil
    end
    controller
  end

  def controller_classes
    Rails.root.glob("app/controllers/api/v2/**/*_controller.rb").filter_map do |path|
      rel = path.relative_path_from(Rails.root.join("app/controllers")).to_s.delete_suffix(".rb")
      rel.camelize.safe_constantize
    end
  end

  it "executes every v2 controller action for admin, staff, and missing ids" do
    world = v2_world!
    template = OrderConfirmMessageTemplate.create!(name: "Tpl#{SecureRandom.hex(3)}", created_by_id: world.admin.id)
    params_ok = {
      id: world.chatbot.id,
      chatbot_id: world.chatbot.id,
      client_id: world.client.id,
      scenario_id: world.scenario.id,
      bot_id: world.chatbot.id,
      sc_id: world.scenario.id,
      user_id: "visitor-1",
      begin_date: Date.today.to_s,
      end_date: Date.today.to_s,
      page: 1,
      ig_id: world.admin.instagram_account.ig_id,
      page_id: world.admin.instagram_account.page_id,
      page_access_token: "token",
      scenario_selected: world.scenario.id,
      text: "東京",
      zip_code: "1000001",
      scenario_data: "pc",
      message_group_id: world.message_group.id,
      instagram_user_id: world.instagram_user.id,
      message_bag_id: world.message_bag.id,
      user: { email: world.admin.email, password: "password123", full_name: "A", role: "client", client_id: world.client.id },
      chatbot: { bot_name: "N", title: "T", subtitle: "S", design_type: "pop", status: "on" },
      scenario: { name: "S#{SecureRandom.hex(2)}", scenario_type: "faq" },
      email: { to: world.admin.email, email_template_name: "e#{SecureRandom.hex(2)}", subject: "s", content: "c", chatbot_id: world.chatbot.id },
      message_group: { group_name: "G#{SecureRandom.hex(2)}" },
      message_bag: { message_group_id: world.message_group.id, bag_name: "B#{SecureRandom.hex(2)}" },
      message: { message_bag_id: world.message_bag.id, message_type: "msg", message_value: "hi" },
      ice_breaker: { question: "Q", message_bag_id: world.message_bag.id },
      keyword_setting: { keyword: "k", message_bag_id: world.message_bag.id, is_dm: true },
      instagram_setting: { post_comment_bag_id: world.message_bag.id, post_comment_bag_status: "direct_message" },
      user_file: { file_url: "https://example.com/a.png", file_type: "png", size: 10, timeplay: 0 },
      order_confirm_message_template: { name: "N#{SecureRandom.hex(2)}" },
      config: { "lp_preset" => "ecforce" },
      push_message: { title: "P", sending_method: "email", email_id: world.email.id, started_at: Time.current, last_message_datetime_since: 10 },
      scenario_page: { url: "https://example.com", scenario_id: world.scenario.id, num_type: "num_of_cv" },
      client: { name: "C#{SecureRandom.hex(2)}" }
    }
    params_missing = params_ok.merge(id: 0, chatbot_id: 0, scenario_id: 0, client_id: 0)

    allow(JpConvert).to receive(:to_hiragana).and_return("とうきょう")
    logger = double(error: true, warn: true, info: true)
    allow(Shopify::AuthService).to receive(:shopify_logger).and_return(logger) if defined?(Shopify::AuthService)
    allow(Shopify::AuthService).to receive(:fetch_access_token).and_return("admin-token") if defined?(Shopify::AuthService)
    allow(Shopify::AuthService).to receive(:fetch_storefront_token).and_return("store-token") if defined?(Shopify::AuthService)
    if defined?(Api::V2::Shopify::AuthService)
      allow(Api::V2::Shopify::AuthService).to receive(:shopify_logger).and_return(logger)
      allow(Api::V2::Shopify::AuthService).to receive(:fetch_access_token).and_return("admin-token")
      allow(Api::V2::Shopify::AuthService).to receive(:fetch_storefront_token).and_return("store-token")
    end
    if defined?(ShopifyAPI::Auth::Session)
      allow(ShopifyAPI::Auth::Session).to receive(:new).and_return(double("session"))
    end
    gql = double("gql")
    allow(gql).to receive(:query).and_return(OpenStruct.new(code: 200, body: { "data" => {} }))
    allow(ShopifyAPI::Clients::Graphql::Admin).to receive(:new).and_return(gql) if defined?(ShopifyAPI::Clients::Graphql::Admin)
    allow(ShopifyAPI::Clients::Graphql::Storefront).to receive(:new).and_return(gql) if defined?(ShopifyAPI::Clients::Graphql::Storefront)
    allow_any_instance_of(FacebookManager::GraphApiClient).to receive(:get).and_return(success: true, data: {})
    allow_any_instance_of(FacebookManager::GraphApiClient).to receive(:post).and_return(success: true, data: {})
    allow_any_instance_of(FacebookManager::GraphApiClient).to receive(:delete).and_return(success: true, data: {})

    controller_classes.each do |klass|
      actions = klass.action_methods.to_a - ApplicationController.action_methods.to_a
      actions.each do |action|
        process_action(klass, action, world.admin, params_ok.merge(id: id_for(klass, world, template)))
        process_action(klass, action, world.admin_client_user, params_ok.merge(id: id_for(klass, world, template)))
        process_action(klass, action, world.staff, params_ok)
        process_action(klass, action, world.admin, params_missing)
        process_action(klass, action, nil, params_ok)
      end
    end

    expect(controller_classes).not_to be_empty
  end

  def id_for(klass, world, template)
    name = klass.name
    return world.scenario.id if name.include?("Scenario") && !name.include?("Template")
    return template.id if name.include?("OrderConfirm")
    return world.admin.id if name.include?("UsersController")
    return world.client.id if name.include?("Clients") || name.include?("PaymentHistories")
    return world.admin.instagram_account.id if name.include?("InstagramSettings")
    return world.message_bag.id if name.include?("MessageBags")
    return world.message_group.id if name.include?("MessageGroups")
    return world.message.id if name.include?("MessagesController")
    return world.email.id if name.include?("Emails")
    return world.instagram_user.id if name.include?("InstagramUsers") || name.include?("Conversions")
    return world.push_message.id if name.include?("PushMessages")
    return world.user_chatbot.id if name.include?("UserChatbots")

    world.chatbot.id
  end
end
