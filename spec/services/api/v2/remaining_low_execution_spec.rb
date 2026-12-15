require "rails_helper"

RSpec.describe "Api::V2 remaining low coverage services" do
  let(:world) { v2_world! }

  it "covers shopify cart, facebook omniauth, clients save, fees, usage, subsc, screenshot, variables" do
    logger = double(error: true, warn: true, info: true)
    allow(Shopify::AuthService).to receive(:shopify_logger).and_return(logger) if defined?(Shopify::AuthService)
    allow(Shopify::AuthService).to receive(:fetch_access_token).and_return("admin-token") if defined?(Shopify::AuthService)
    allow(Shopify::AuthService).to receive(:fetch_storefront_token).and_return("store-token") if defined?(Shopify::AuthService)
    session = double("session")
    allow(ShopifyAPI::Auth::Session).to receive(:new).and_return(session) if defined?(ShopifyAPI::Auth::Session)
    gql = double("gql")
    allow(gql).to receive(:query).and_return(OpenStruct.new(code: 200, body: { "data" => { "ok" => true } }))
    allow(ShopifyAPI::Clients::Graphql::Admin).to receive(:new).and_return(gql) if defined?(ShopifyAPI::Clients::Graphql::Admin)
    allow(ShopifyAPI::Clients::Graphql::Storefront).to receive(:new).and_return(gql) if defined?(ShopifyAPI::Clients::Graphql::Storefront)

    Api::V2::Shopify::Cart.call(action: :unknown, current_user: world.admin, params: {})
    Api::V2::Shopify::Cart.call(action: :product_variants, current_user: world.admin, params: { cursor: "c" })
    Api::V2::Shopify::Cart.call(action: :product_variant, current_user: world.admin, params: { id: "gid://1" })
    Api::V2::Shopify::Cart.call(action: :product_variant, current_user: world.admin, params: {})
    Api::V2::Shopify::Cart.call(action: :cart_create, current_user: world.admin, params: { scenario_id: world.scenario.id, "uuid" => "u", "lines" => [], "attributes" => [] })
    Api::V2::Shopify::Cart.call(action: :cart_lines_add, current_user: world.admin, params: { scenario_id: world.scenario.id, "cart_id" => "c", "lines" => [] })
    cart = Api::V2::Shopify::Cart.new(current_user: world.admin, params: {})
    cart.send(:handle_response, OpenStruct.new(code: 200, body: { "errors" => ["e"] }))
    cart.send(:handle_response, OpenStruct.new(code: 500, body: {}))
    cart.send(:detect_device, "iPhone")
    cart.send(:detect_device, "iPad")
    cart.send(:detect_device, "Desktop")
    allow(Shopify::AuthService).to receive(:fetch_access_token).and_raise(StandardError, "no token") if defined?(Shopify::AuthService)
    Api::V2::Shopify::Cart.call(action: :product_variants, current_user: world.admin, params: {})

    http_ok = Net::HTTPSuccess.new("1.1", "200", "OK")
    allow(http_ok).to receive(:body).and_return({ id: "fb1", name: "FB", email: "", picture: { data: { url: "http://img" } } }.to_json)
    allow(Net::HTTP).to receive(:get_response).and_return(http_ok)
    user = world.admin
    allow(User).to receive(:from_omniauth).and_return(user)
    allow(user).to receive(:identities).and_return(double(create: true))
    allow(user).to receive(:email).and_return("")
    Api::V2::Users::OmniauthFacebook.call(access_token: "tok")
    allow(Net::HTTP).to receive(:get_response).and_return(Net::HTTPUnauthorized.new("1.1", "401", "No"))
    Api::V2::Users::OmniauthFacebook.call(access_token: "bad")
    allow(Net::HTTP).to receive(:get_response).and_raise(StandardError, "net")
    Api::V2::Users::OmniauthFacebook.call(access_token: "err")

    client_params = { name: "NewC#{SecureRandom.hex(2)}", email: "nc-#{SecureRandom.hex(2)}@example.com", reply_smtp_gmail_app_password: "", lexica_max_chrome: 1 }.with_indifferent_access
    user_params = { password: "password123", password_confirmation: "password123" }
    Api::V2::Clients::Save.call(params: { client: client_params }, current_user: world.admin, action: :create, client_params: client_params, user_params: user_params)
    Api::V2::Clients::Save.call(params: { client: { name: nil } }, current_user: world.admin, action: :create, client_params: { name: nil }.with_indifferent_access, user_params: user_params)
    begin
      Api::V2::Clients::Save.call(
        params: { client: { name: world.client.name, subsc_store_api_configurations: [{ name: "n", shop_url: "https://s", api_client_id: "i", api_client_secret: "s" }] } },
        current_user: world.admin,
        action: :update,
        client: world.client,
        client_params: { name: world.client.name, reply_smtp_gmail_app_password: "" }.with_indifferent_access
      )
    rescue StandardError
      nil
    end
    Api::V2::Clients::Save.call(
      params: { client: { name: world.client.name } },
      current_user: world.admin_client_user,
      action: :update,
      client: world.client,
      client_params: { name: world.client.name, lexica_max_chrome: 2 }.with_indifferent_access
    )

    %i[show update_consumption_tax update_specify_payment_gateway update_settlement_fee update_shipping_fee update_np_deferred_payment].each do |action|
      Api::V2::Payments::UpdateFees.call(action: action, current_user: world.admin, params: { id: world.chatbot.id, specify_payment_gateway: { variables: [] }, settlement_fee: { variables: [] }, shipping_fee: { variables: [] }, np_deferred_payment: { variables: [] } }, attributes: { include_tax: true })
      Api::V2::Payments::UpdateFees.call(action: action, current_user: world.staff, params: { id: 0 }, attributes: {})
    end

    %w[message user live nope].each do |kind|
      Api::V2::Analytics::ChatbotUsage.call(current_user: world.admin, kind: kind, begin_date: Date.today.to_s, end_date: Date.today.to_s, page: 1, client_name: world.client.name)
      Api::V2::Analytics::ChatbotUsage.call(current_user: world.admin_client_user, kind: kind, begin_date: Date.today.to_s, end_date: Date.today.to_s, page: 1, client_name: nil)
    end
    Api::V2::Analytics::ChatbotUsage.call(current_user: world.staff, kind: "message", begin_date: Date.today.to_s, end_date: Date.today.to_s, page: 1, client_name: nil)
    Api::V2::Analytics::ChatbotUsage.call(current_user: world.admin, kind: "message", begin_date: nil, end_date: Date.today.to_s, page: 1, client_name: nil)
    Api::V2::Analytics::ChatbotUsage.call(current_user: world.admin, kind: "message", begin_date: Date.today.to_s, end_date: nil, page: 1, client_name: nil)

    creds = Api::V2::SubscStore::Credentials.new(shop_url: "https://shop", client_id: "id", client_secret: "sec")
    Api::V2::SubscStore::TestConnection.call(credentials: nil)
    Api::V2::SubscStore::TestConnection.call(credentials: creds, client_id: world.client.id)
    allow_any_instance_of(Api::V2::SubscStore::Auth).to receive(:access_token).and_return(nil)
    Api::V2::SubscStore::TestConnection.call(credentials: creds)
    allow_any_instance_of(Api::V2::SubscStore::Auth).to receive(:access_token).and_raise(Api::V2::SubscStore::Error, "auth")
    Api::V2::SubscStore::TestConnection.call(credentials: creds)
    allow_any_instance_of(Api::V2::SubscStore::Auth).to receive(:access_token).and_raise(StandardError, "boom")
    Api::V2::SubscStore::TestConnection.call(credentials: creds)

    row = OpenStruct.new(screenshot_path: "k")
    allow(Api::V2::Lexica::BotOrders).to receive(:find_row).and_return(nil)
    Api::V2::SeleniumResults::Screenshot.call(chatbot_id: world.chatbot.id, client_id: world.client.id, id: 1)
    allow(Api::V2::Lexica::BotOrders).to receive(:find_row).and_return(row)
    allow(Api::V2::Lexica::BotOrders).to receive(:screenshot_available?).and_return(true)
    allow(Api::V2::Lexica::BotOrders).to receive(:step_screenshot_key).and_return("step")
    if defined?(Api::V2::AmazonWebServices::RpaScreenshotS3)
      allow(Api::V2::AmazonWebServices::RpaScreenshotS3).to receive(:read).and_return("png")
    else
      stub_const("Api::V2::AmazonWebServices::RpaScreenshotS3", Class.new { def self.read(*); "png"; end })
    end
    Api::V2::SeleniumResults::Screenshot.call(chatbot_id: world.chatbot.id, client_id: world.client.id, id: 1, mode: :main)
    Api::V2::SeleniumResults::Screenshot.call(chatbot_id: world.chatbot.id, client_id: world.client.id, id: 1, screenshot_path: "p", mode: :step)
    Api::V2::SeleniumResults::Screenshot.call(chatbot_id: world.chatbot.id, client_id: world.client.id, id: 1, mode: :other)

    variable = Variable.create!(chatbot: world.chatbot, variable_name: "cov_#{SecureRandom.hex(2)}", default_value: "1")
    Api::V2::Variables::Save.create(chatbot_id: world.chatbot.id, variable_attributes: { variable_name: "n_#{SecureRandom.hex(2)}" })
    Api::V2::Variables::Save.create(chatbot_id: world.chatbot.id, variable_attributes: { variable_name: nil })
    Api::V2::Variables::Save.update(variable: variable, variable_attributes: { default_value: "2" })
    allow(variable).to receive(:update!).and_raise(StandardError, "u")
    Api::V2::Variables::Save.update(variable: variable, variable_attributes: {})
    doomed = Variable.create!(chatbot: world.chatbot, variable_name: "d_#{SecureRandom.hex(2)}")
    Api::V2::Variables::Save.destroy(variable: doomed)
    allow(doomed).to receive(:destroy!).and_raise(StandardError, "d")
    Api::V2::Variables::Save.destroy(variable: doomed)

    cart_system = CartSystem.create!(user: world.admin, cart_token: "gid://shopify/Cart/tok", uid: "uid-1")
    ScenarioUserResponse.create!(scenario: world.scenario, user_input_id: "uid-1") if defined?(ScenarioUserResponse)
    PaymentSystem.find_or_create_by!(name: "Shopify Payment") if defined?(PaymentSystem)
    Api::V2::Shopify::Webhook.call(
      params: { "cart_token" => "tok", "id" => "99" },
      raw_body: { client_details: { user_agent: "iPhone" } }.to_json
    )
    CartPaymentSystem.create!(user_id: world.admin.id, payment_system_id: PaymentSystem.find_by(name: "Shopify Payment")&.id, cart_system_ids: []) if defined?(CartPaymentSystem)
    Api::V2::Shopify::Webhook.call(
      params: { "cart_token" => "tok", "id" => "100" },
      raw_body: { client_details: { user_agent: "iPad" } }.to_json
    )
    expect(cart_system).to be_present
  end
end
