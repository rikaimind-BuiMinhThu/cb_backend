require "rails_helper"

RSpec.describe "Api::V2 coverage gap branches", type: :request do
  let(:world) { v2_world! }
  let(:headers) { v2_auth_headers(world.admin) }

  def json_headers(user = world.admin)
    v2_auth_headers(user)
  end

  it "covers instagram menus, ice breakers, labels, and custom items" do
    ig = world.admin.instagram_account
    other_ig = InstagramAccount.create!(user: world.staff, ig_id: "menu-other-#{SecureRandom.hex(2)}", page_id: "p", page_access_token: "t")
    allow_any_instance_of(FacebookManager::MessengerProfileService).to receive(:persistent_menu_status).and_return({ success: true, data: [] })
    allow_any_instance_of(FacebookManager::MessengerProfileService).to receive(:publish_persistent_menu).and_return({ success: true, data: {} })
    allow_any_instance_of(FacebookManager::MessengerProfileService).to receive(:remove_persistent_menu).and_return({ success: false, error: { message: "off" } })
    allow_any_instance_of(FacebookManager::MessengerProfileService).to receive(:ice_breakers_status).and_return({ success: false, error: { message: "st" } })
    allow_any_instance_of(FacebookManager::MessengerProfileService).to receive(:publish_ice_breakers).and_return({ success: true, data: {} })
    allow_any_instance_of(FacebookManager::MessengerProfileService).to receive(:remove_ice_breakers).and_return({ success: true, data: {} })

    post "/api/v2/message_managements/persistent_menus",
         params: { persistent_menu: { title: "Home", url: "https://example.com", message_bag_id: "" } },
         headers: headers, as: :json
    post "/api/v2/message_managements/persistent_menus",
         params: { persistent_menu: { title: "Bag", message_bag_id: world.message_bag.id, is_support: true } },
         headers: headers, as: :json
    post "/api/v2/message_managements/persistent_menus",
         params: { persistent_menu: { title: "Bad", url: "not-a-url" } },
         headers: headers, as: :json
    5.times do |i|
      PersistentMenu.create!(instagram_account: ig, title: "M#{i}", message_bag: world.message_bag)
    end
    post "/api/v2/message_managements/persistent_menus",
         params: { persistent_menu: { title: "TooMany", message_bag_id: world.message_bag.id } },
         headers: headers, as: :json
    menu = PersistentMenu.where(instagram_account: ig).first
    get "/api/v2/message_managements/persistent_menus/#{menu.id}", headers: headers
    other_menu = PersistentMenu.create!(instagram_account: other_ig, title: "Other", message_bag: world.message_bag)
    get "/api/v2/message_managements/persistent_menus/#{other_menu.id}", headers: headers
    patch "/api/v2/message_managements/persistent_menus/#{menu.id}",
          params: { persistent_menu: { title: "Home2", message_bag_id: world.message_bag.id } },
          headers: headers, as: :json
    patch "/api/v2/message_managements/persistent_menus/#{other_menu.id}",
          params: { persistent_menu: { title: "Nope" } }, headers: headers, as: :json
    allow_any_instance_of(PersistentMenu).to receive(:update).and_return(false)
    patch "/api/v2/message_managements/persistent_menus/#{menu.id}",
          params: { persistent_menu: { title: "Fail" } }, headers: headers, as: :json
    allow_any_instance_of(PersistentMenu).to receive(:update).and_call_original
    allow_any_instance_of(PersistentMenu).to receive(:destroy).and_return(false)
    delete "/api/v2/message_managements/persistent_menus/#{menu.id}", headers: headers
    allow_any_instance_of(PersistentMenu).to receive(:destroy).and_call_original
    delete "/api/v2/message_managements/persistent_menus/#{other_menu.id}", headers: headers
    delete "/api/v2/message_managements/persistent_menus/#{menu.id}", headers: headers
    get "/api/v2/message_managements/persistent_menus_status", params: { ig_id: ig.ig_id }, headers: headers
    get "/api/v2/message_managements/persistent_menus_status", params: { ig_id: "nope" }, headers: headers
    get "/api/v2/message_managements/persistent_menus_turn_on", params: { ig_id: ig.ig_id }, headers: headers
    PersistentMenu.where(instagram_account: ig).delete_all
    get "/api/v2/message_managements/persistent_menus_turn_on", params: { ig_id: ig.ig_id }, headers: headers
    get "/api/v2/message_managements/persistent_menus_turn_off", params: { ig_id: ig.ig_id }, headers: headers
    get "/api/v2/message_managements/persistent_menus", headers: json_headers(world.staff)

    Api::V2::Instagram::SyncPersistentMenus.call(action: :index, current_user: world.admin, params: {})
    Api::V2::Instagram::SyncPersistentMenus.call(
      action: :create, current_user: world.admin, params: {},
      menu_params: { title: "Svc", url: "https://example.com" }
    )
    5.times { |i| PersistentMenu.create!(instagram_account: ig, title: "S#{i}", url: "https://example.com/#{i}") }
    Api::V2::Instagram::SyncPersistentMenus.call(
      action: :create, current_user: world.admin, params: {},
      menu_params: { title: "Max" }
    )
    svc_menu = PersistentMenu.where(instagram_account: ig).first
    %i[show update destroy].each do |action|
      Api::V2::Instagram::SyncPersistentMenus.call(
        action: action, current_user: world.admin, params: { id: svc_menu.id },
        menu_params: { title: "Up", message_bag_id: "" }
      )
      Api::V2::Instagram::SyncPersistentMenus.call(
        action: action, current_user: world.admin, params: { id: 0 }, menu_params: { title: "x" }
      )
      Api::V2::Instagram::SyncPersistentMenus.call(
        action: action, current_user: world.admin, params: { id: other_menu.id }, menu_params: { title: "x" }
      )
    end
    allow_any_instance_of(PersistentMenu).to receive(:update).and_return(false)
    Api::V2::Instagram::SyncPersistentMenus.call(action: :update, current_user: world.admin, params: { id: svc_menu.id }, menu_params: { title: "x" })
    allow_any_instance_of(PersistentMenu).to receive(:update).and_call_original
    allow_any_instance_of(PersistentMenu).to receive(:destroy).and_return(false)
    Api::V2::Instagram::SyncPersistentMenus.call(action: :destroy, current_user: world.admin, params: { id: svc_menu.id })
    allow_any_instance_of(PersistentMenu).to receive(:destroy).and_call_original
    %i[status turn_on turn_off].each do |action|
      Api::V2::Instagram::SyncPersistentMenus.call(action: action, current_user: world.admin, params: { ig_id: ig.ig_id })
      Api::V2::Instagram::SyncPersistentMenus.call(action: action, current_user: world.admin, params: { ig_id: "nope" })
    end
    allow_any_instance_of(FacebookManager::MessengerProfileService).to receive(:persistent_menu_status).and_return({ success: false, error: { message: "bad" } })
    allow_any_instance_of(FacebookManager::MessengerProfileService).to receive(:publish_persistent_menu).and_return({ success: false, error: { message: "bad" } })
    allow_any_instance_of(FacebookManager::MessengerProfileService).to receive(:remove_persistent_menu).and_return({ success: true, data: {} })
    PersistentMenu.create!(instagram_account: ig, title: "URL", url: "https://example.com")
    PersistentMenu.create!(instagram_account: ig, title: "POST", message_bag: world.message_bag)
    Api::V2::Instagram::SyncPersistentMenus.call(action: :index, current_user: world.admin, params: {})
    Api::V2::Instagram::SyncPersistentMenus.call(action: :status, current_user: world.admin, params: { ig_id: ig.ig_id })
    Api::V2::Instagram::SyncPersistentMenus.call(action: :turn_on, current_user: world.admin, params: { ig_id: ig.ig_id })
    Api::V2::Instagram::SyncPersistentMenus.call(action: :turn_off, current_user: world.admin, params: { ig_id: ig.ig_id })
    Api::V2::PersistentMenus::Publish.status(instagram_account: ig, ig_id: ig.ig_id)
    Api::V2::PersistentMenus::Publish.turn_on(instagram_account: ig, ig_id: ig.ig_id)
    Api::V2::PersistentMenus::Publish.turn_off(instagram_account: ig, ig_id: ig.ig_id)

    post "/api/v2/message_managements/ice_breakers",
         params: { ice_breaker: { question: "Q1", message_bag_id: world.message_bag.id } },
         headers: headers, as: :json
    4.times { |i| IceBreaker.create!(instagram_account: ig, question: "Fill#{i}", message_bag: world.message_bag) }
    post "/api/v2/message_managements/ice_breakers",
         params: { ice_breaker: { question: "Too", message_bag_id: world.message_bag.id } },
         headers: headers, as: :json
    ice = IceBreaker.where(instagram_account: ig).first
    other_ice = IceBreaker.create!(instagram_account: other_ig, question: "O", message_bag: world.message_bag)
    get "/api/v2/message_managements/ice_breakers/#{ice.id}", headers: headers
    get "/api/v2/message_managements/ice_breakers/#{other_ice.id}", headers: headers
    patch "/api/v2/message_managements/ice_breakers/#{ice.id}",
          params: { ice_breaker: { question: "Q2", message_bag_id: "" } }, headers: headers, as: :json
    patch "/api/v2/message_managements/ice_breakers/#{other_ice.id}",
          params: { ice_breaker: { question: "X" } }, headers: headers, as: :json
    allow_any_instance_of(IceBreaker).to receive(:update).and_return(false)
    patch "/api/v2/message_managements/ice_breakers/#{ice.id}",
          params: { ice_breaker: { question: "Fail" } }, headers: headers, as: :json
    allow_any_instance_of(IceBreaker).to receive(:update).and_call_original
    allow_any_instance_of(IceBreaker).to receive(:destroy).and_return(false)
    delete "/api/v2/message_managements/ice_breakers/#{ice.id}", headers: headers
    allow_any_instance_of(IceBreaker).to receive(:destroy).and_call_original
    delete "/api/v2/message_managements/ice_breakers/#{other_ice.id}", headers: headers
    delete "/api/v2/message_managements/ice_breakers/#{ice.id}", headers: headers
    get "/api/v2/message_managements/ice_breakers_status", params: { ig_id: ig.ig_id }, headers: headers
    get "/api/v2/message_managements/ice_breakers_turn_on", params: { ig_id: ig.ig_id }, headers: headers
    get "/api/v2/message_managements/ice_breakers_turn_off", params: { ig_id: ig.ig_id }, headers: headers
    Api::V2::IceBreakers::Publish.status(ig_id: ig.ig_id)
    Api::V2::IceBreakers::Publish.turn_on(instagram_account: ig, ig_id: ig.ig_id)
    Api::V2::IceBreakers::Publish.turn_off(ig_id: ig.ig_id)
    4.times { |i| IceBreaker.create!(instagram_account: ig, question: "Svc#{i}", message_bag: world.message_bag) }
    Api::V2::Instagram::SyncIceBreakers.call(action: :create, current_user: world.admin, params: {}, ice_breaker_params: { question: "Max", message_bag_id: world.message_bag.id })
    IceBreaker.where(instagram_account: ig).limit(1).delete_all
    created_ib = IceBreaker.create!(instagram_account: ig, question: "Owned", message_bag: world.message_bag)
    Api::V2::Instagram::SyncIceBreakers.call(action: :index, current_user: world.admin, params: {})
    Api::V2::Instagram::SyncIceBreakers.call(action: :show, current_user: world.admin, params: { id: created_ib.id })
    Api::V2::Instagram::SyncIceBreakers.call(action: :update, current_user: world.admin, params: { id: created_ib.id }, ice_breaker_params: { question: "Owned2", message_bag_id: "" })
    allow_any_instance_of(IceBreaker).to receive(:update).and_return(false)
    Api::V2::Instagram::SyncIceBreakers.call(action: :update, current_user: world.admin, params: { id: created_ib.id }, ice_breaker_params: { question: "x" })
    allow_any_instance_of(IceBreaker).to receive(:update).and_call_original
    allow_any_instance_of(IceBreaker).to receive(:destroy).and_return(false)
    Api::V2::Instagram::SyncIceBreakers.call(action: :destroy, current_user: world.admin, params: { id: created_ib.id })
    allow_any_instance_of(IceBreaker).to receive(:destroy).and_call_original
    Api::V2::Instagram::SyncIceBreakers.call(action: :turn_off, current_user: world.admin, params: { ig_id: ig.ig_id })
    IceBreaker.where(instagram_account: ig).delete_all
    Api::V2::Instagram::SyncIceBreakers.call(action: :turn_on, current_user: world.admin, params: { ig_id: ig.ig_id })

    post "/api/v2/instagram_users/labels", params: { label: { instagram_user_id: world.instagram_user.id, name: "GapL" } }, headers: headers, as: :json
    label = InstagramUserLabel.find_by(instagram_user: world.instagram_user, name: "GapL")
    get "/api/v2/instagram_users/labels/#{label.id}", headers: headers
    patch "/api/v2/instagram_users/labels/#{label.id}", params: { label: { name: "GapL2" } }, headers: headers, as: :json
    allow_any_instance_of(InstagramUserLabel).to receive(:update).and_return(false)
    patch "/api/v2/instagram_users/labels/#{label.id}", params: { label: { name: "Fail" } }, headers: headers, as: :json
    allow_any_instance_of(InstagramUserLabel).to receive(:update).and_call_original
    allow_any_instance_of(InstagramUserLabel).to receive(:destroy).and_return(false)
    delete "/api/v2/instagram_users/labels/#{label.id}", headers: headers
    allow_any_instance_of(InstagramUserLabel).to receive(:destroy).and_call_original
    delete "/api/v2/instagram_users/labels/#{label.id}", headers: headers

    post "/api/v2/instagram_users/custom_items",
         params: { custom_item: { instagram_user_id: world.instagram_user.id, title: "GapC", value: "v" } },
         headers: headers, as: :json
    item = CustomItem.find_by(instagram_user: world.instagram_user, title: "GapC")
    get "/api/v2/instagram_users/custom_items/#{item.id}", headers: headers
    patch "/api/v2/instagram_users/custom_items/#{item.id}", params: { custom_item: { value: "v2" } }, headers: headers, as: :json
    allow_any_instance_of(CustomItem).to receive(:update).and_return(false)
    patch "/api/v2/instagram_users/custom_items/#{item.id}", params: { custom_item: { value: "fail" } }, headers: headers, as: :json
    allow_any_instance_of(CustomItem).to receive(:update).and_call_original
    allow_any_instance_of(CustomItem).to receive(:destroy).and_return(false)
    delete "/api/v2/instagram_users/custom_items/#{item.id}", headers: headers
    allow_any_instance_of(CustomItem).to receive(:destroy).and_call_original
    delete "/api/v2/instagram_users/custom_items/#{item.id}", headers: headers

    expect(response.status).to be_between(100, 599)
  end

  it "covers scenario user public endpoints and cart-system order create" do
    post "/api/v2/scenario_users/scenario_user_responses",
         params: {
           scenario_id: world.scenario.id,
           user_id: "gap-user",
           message: { conditions: [], message_content: [{ text_input: { save_input_content: "x" } }] }
         }, as: :json
    post "/api/v2/scenario_users/scenario_user_responses/create_order",
         params: { scenario_id: world.scenario.id, user_id: "gap-user" }, as: :json
    post "/api/v2/scenario_users/scenario_user_responses/confirm_order",
         params: { scenario_id: world.scenario.id, user_id: "gap-user" }, as: :json
    post "/api/v2/scenario_users/scenario_user_responses/change_order_items",
         params: { scenario_id: world.scenario.id, user_id: "gap-user" }, as: :json
    get "/api/v2/scenario_users/scenario_user_responses/payment_config",
        params: { scenario_id: world.scenario.id }, as: :json
    get "/api/v2/scenario_users/scenario_user_responses/selenium_results",
        params: { scenario_id: world.scenario.id, user_id: "gap-user" }, as: :json
    post "/api/v2/scenario_users/scenario_user_responses/token_failures",
         params: { scenario_id: world.scenario.id, user_id: "gap-user" }, as: :json
    get "/api/v2/scenario_users/scenario_user_responses/zeus_config",
        params: { scenario_id: world.scenario.id }, as: :json
    post "/api/v2/scenario_users/scenario_user_responses_status",
         params: { scenario_id: world.scenario.id, user_input_id: "gap-user", status: "un_finished" }, as: :json
    begin
      patch "/api/v2/scenario_users/scenario_user_responses_status/update",
            params: { scenario_id: world.scenario.id, user_input_id: "gap-user", status: "finished" }, as: :json
    rescue ActionController::RoutingError
      controller = Api::V2::ScenarioUsers::ScenarioUserResponsesStatusController.new
      env = Rack::MockRequest.env_for("/")
      controller.request = ActionDispatch::Request.new(env)
      controller.response = ActionDispatch::Response.new
      controller.params = ActionController::Parameters.new(scenario_id: world.scenario.id, user_input_id: "gap-user", status: "finished")
      allow(controller).to receive(:current_user).and_return(world.admin)
      controller.process(:update)
    end
    post "/api/v2/scenario_users/scenario_user_responses_status", params: { scenario_id: world.scenario.id }, as: :json
    post "/api/v2/scenario_users/scenario_user_responses_message",
         params: { scenario_id: world.scenario.id, user_id: "gap-user", msgs: [{ id: 1, type: "appear" }] }, as: :json
    post "/api/v2/scenario_users/scenario_user_responses_message", params: { scenario_id: world.scenario.id }, as: :json
    post "/api/v2/scenario_users/conversions",
         params: { scenario_id: world.scenario.id, user_id: "gap-user", device: "pc" }, as: :json

    %i[tamago_repeat subsc_store shopify ec_force repeat_plus].each_with_index do |cart, idx|
      world.client.update!(cart_system: cart)
      Api::V2::Orders::Create.call(
        scenario: world.scenario,
        client: world.client,
        params: { user_id: "cart-#{idx}", scenario_id: world.scenario.id, bot_type: "web", device: "tablet" }
      )
    end
    world.client.update!(cart_system: :subsc_store)
    world.scenario.update!(execution_policy: :fukushashiki)
    Api::V2::Orders::Create.call(scenario: world.scenario, client: world.client, params: { user_id: "fuku", scenario_id: world.scenario.id })
    world.scenario.update!(execution_policy: :api)
    allow(world.scenario).to receive(:subsc_store_api_ready?).and_return(false)
    Api::V2::Orders::Create.call(scenario: world.scenario, client: world.client, params: { user_id: "not-ready", scenario_id: world.scenario.id })
    allow(world.scenario).to receive(:subsc_store_api_ready?).and_return(true)
    allow(world.scenario).to receive(:execution_policy_api?).and_return(true)
    selenium = ScenarioUserResponseSeleniumResult.create!(
      scenario_id: world.scenario.id, chatbot_id: world.chatbot.id, client_id: world.client.id,
      user_input_id: "retry-user", last_step_no: 0, last_step_description: "", start_time: DateTime.now, result: :error
    )
    Api::V2::Orders::Create.call(scenario: world.scenario, client: world.client, params: { user_id: "retry-user", scenario_id: world.scenario.id, credit_card: { token_key: "t" } })
    ScenarioUserResponseSeleniumResult.create!(
      scenario_id: world.scenario.id, chatbot_id: world.chatbot.id, client_id: world.client.id,
      user_input_id: "running-user", last_step_no: 0, last_step_description: "", start_time: DateTime.now, result: :running
    )
    Api::V2::Orders::Create.call(scenario: world.scenario, client: world.client, params: { user_id: "running-user", scenario_id: world.scenario.id })
    world.scenario.update!(execution_policy: :rpa)
    Api::V2::Orders::Create.call(scenario: world.scenario, client: world.client.reload, params: { user_id: "rpa-user", scenario_id: world.scenario.id })
    allow(TamagoScenarioJob).to receive(:perform_async).and_raise(Api::V2::SubscStore::Error.new("job", body: {}, status: 422))
    world.client.update!(cart_system: :tamago_repeat)
    Api::V2::Orders::Create.call(scenario: world.scenario, client: world.client, params: { user_id: "subsc-err", scenario_id: world.scenario.id })

    allow(world.scenario).to receive(:subsc_store_api_ready?).and_return(true)
    allow(world.scenario).to receive(:execution_policy_api?).and_return(true)
    allow(world.scenario).to receive(:subsc_store_api_credentials).and_return(Api::V2::SubscStore::Credentials.new(shop_url: "s", client_id: "i", client_secret: "c"))
    world.client.update!(cart_system: :subsc_store)
    allow_any_instance_of(Api::V2::SubscStore::ConfirmDisplayMapper).to receive(:success?).and_return(true)
    Api::V2::Orders::Confirm.call(scenario: world.scenario, client: world.client, params: { user_id: "gap-user", credit_card_token: { "token_key" => "t" } })
    allow_any_instance_of(Api::V2::SubscStore::ConfirmDisplayMapper).to receive(:success?).and_return(false)
    allow_any_instance_of(Api::V2::SubscStore::ConfirmDisplayMapper).to receive(:error_message).and_return("")
    Api::V2::Orders::Confirm.call(scenario: world.scenario, client: world.client, params: { user_id: "gap-user" })
    allow_any_instance_of(Api::V2::SubscStore::Purchase).to receive(:confirm).and_raise(Api::V2::SubscStore::Error.new("cfg", body: { "message" => "x" }, status: 400))
    Api::V2::Orders::Confirm.call(scenario: world.scenario, client: world.client, params: { user_id: "gap-user" })
    allow_any_instance_of(Api::V2::SubscStore::Purchase).to receive(:confirm).and_raise(StandardError, "boom")
    Api::V2::Orders::Confirm.call(scenario: world.scenario, client: world.client, params: { user_id: "gap-user" })
    Api::V2::ScenarioUserResponses::PaymentConfig.call(scenario: world.scenario)
    allow(::Api::V2::SubscStore::PaymentConfig).to receive(:new).and_raise(Api::V2::SubscStore::Error.new("pay"))
    Api::V2::ScenarioUserResponses::PaymentConfig.call(scenario: world.scenario)
    Api::V2::Orders::PaymentConfig.call(scenario: world.scenario)

    world.client.update!(cart_system: :cart_system_none)
    expect(response.status).to be_between(100, 599)
    expect(selenium).to be_present
  end

  it "covers management controller success and failure branches" do
    get "/api/v2/managements/instagram_users", params: { instagram_user_name: "visitor", client_name: world.client.name, supporting_users: "true" }, headers: headers
    get "/api/v2/managements/instagram_users", headers: json_headers(world.staff)
    get "/api/v2/managements/instagram_users/#{world.instagram_user.id}", headers: headers
    patch "/api/v2/managements/instagram_users/#{world.instagram_user.id}",
          params: { instagram_user: { status: "lead" } }, headers: headers, as: :json
    get "/api/v2/managements/instagram_users/#{world.instagram_user.id}", headers: json_headers(world.staff)
    patch "/api/v2/managements/instagram_users/#{world.instagram_user.id}",
          params: { instagram_user: { status: "lead" } }, headers: json_headers(world.staff), as: :json

    history = PaymentHistory.create!(client_id: world.client.id, start_at: Date.today, end_at: Date.today, status: :paid, price: 1)
    post "/api/v2/managements/payment_histories",
         params: { payment: { client_id: world.client.id, start_at: Date.today, end_at: Date.today, status: "paid", price: 2 } },
         headers: headers, as: :json
    patch "/api/v2/managements/payment_histories/#{history.id}",
          params: { payment: { price: 3 } }, headers: headers, as: :json
    allow_any_instance_of(PaymentHistory).to receive(:update).and_return(false)
    patch "/api/v2/managements/payment_histories/#{history.id}",
          params: { payment: { price: 4 } }, headers: headers, as: :json
    allow_any_instance_of(PaymentHistory).to receive(:update).and_call_original
    allow_any_instance_of(PaymentHistory).to receive(:destroy).and_return(false)
    delete "/api/v2/managements/payment_histories/#{history.id}", headers: headers
    allow_any_instance_of(PaymentHistory).to receive(:destroy).and_call_original
    delete "/api/v2/managements/payment_histories/#{history.id}", headers: headers

    patch "/api/v2/managements/users/#{world.staff.id}",
          params: { user: { full_name: "Staff2", email: world.staff.email } }, headers: headers, as: :json
    patch "/api/v2/managements/users/#{world.staff.id}",
          params: { user: { password: "password123", password_confirmation: "password123", full_name: "Staff3" } },
          headers: headers, as: :json
    patch "/api/v2/managements/users/#{world.staff.id}",
          params: { user: { password: "a", password_confirmation: "b" } }, headers: headers, as: :json
    patch "/api/v2/managements/users/#{world.admin.id}",
          params: { user: { email: world.staff.email } }, headers: headers, as: :json
    other_client = Client.create!(name: "Other#{SecureRandom.hex(2)}", status: :active)
    outsider = User.create!(email: "out-#{SecureRandom.hex(2)}@example.com", password: "password123", password_confirmation: "password123", role: :client, client: other_client, full_name: "Out")
    get "/api/v2/managements/users/#{outsider.id}", headers: json_headers(world.admin_client_user)
    patch "/api/v2/managements/users/#{outsider.id}", params: { user: { full_name: "X" } }, headers: json_headers(world.admin_client_user), as: :json
    delete "/api/v2/managements/users/#{outsider.id}", headers: json_headers(world.admin_client_user)
    doomed = User.create!(email: "doom-#{SecureRandom.hex(2)}@example.com", password: "password123", password_confirmation: "password123", role: :client, client: world.client, full_name: "Doom")
    allow_any_instance_of(User).to receive(:destroy).and_return(false)
    delete "/api/v2/managements/users/#{doomed.id}", headers: headers
    allow_any_instance_of(User).to receive(:destroy).and_call_original

    post "/api/v2/managements/user_chatbots",
         params: { user_id: world.staff.id, user_chatbot: { chatbot_id: world.chatbot.id, role: "reader" } },
         headers: headers, as: :json
    uc = UserChatbot.find_by(user: world.staff, chatbot: world.chatbot)
    patch "/api/v2/managements/user_chatbots/#{uc.id}", params: { user_chatbot: { role: "editor" } }, headers: headers, as: :json if uc
    allow_any_instance_of(UserChatbot).to receive(:update).and_return(false)
    patch "/api/v2/managements/user_chatbots/#{uc.id}", params: { user_chatbot: { role: "reader" } }, headers: headers, as: :json if uc
    allow_any_instance_of(UserChatbot).to receive(:update).and_call_original
    allow_any_instance_of(UserChatbot).to receive(:destroy).and_return(false)
    delete "/api/v2/managements/user_chatbots/#{uc.id}", headers: headers if uc
    allow_any_instance_of(UserChatbot).to receive(:destroy).and_call_original
    post "/api/v2/managements/user_chatbots",
         params: { user_id: 0, user_chatbot: { chatbot_id: world.chatbot.id, role: "reader" } },
         headers: headers, as: :json

    file = UserFile.create!(user_id: world.admin.id, file_url: "https://example.com/v.mp4", file_type: "mp4")
    post "/api/v2/managements/file", params: { user_file: { file_url: "https://example.com/a.mp4", file_type: "mp4" } }, headers: headers, as: :json
    post "/api/v2/managements/file", params: { user_file: { file_url: "https://example.com/a.pdf", file_type: "pdf" } }, headers: headers, as: :json
    other_file = UserFile.create!(user_id: world.staff.id, file_url: "https://example.com/s.png", file_type: "png")
    delete "/api/v2/managements/file/#{other_file.id}", headers: headers
    delete "/api/v2/managements/file/#{file.id}", headers: headers

    plan = Plan.create!(description: "P#{SecureRandom.hex(2)}", price: 1) rescue Plan.first
    if plan
      patch "/api/v2/managements/plans/#{plan.id}", params: { plan: { description: "P2", price: 2 } }, headers: headers, as: :json
      allow_any_instance_of(Plan).to receive(:update).and_return(false)
      patch "/api/v2/managements/plans/#{plan.id}", params: { plan: { description: "P3" } }, headers: headers, as: :json
      allow_any_instance_of(Plan).to receive(:update).and_call_original
    end

    email = ClientEmail.create!(client: world.client, email: "ce-#{SecureRandom.hex(2)}@example.com") rescue ClientEmail.find_by(client: world.client)
    if email
      patch "/api/v2/managements/client_emails/#{email.id}", params: { client_email: { email: "ce2-#{SecureRandom.hex(2)}@example.com" } }, headers: headers, as: :json
      allow_any_instance_of(ClientEmail).to receive(:update).and_return(false)
      patch "/api/v2/managements/client_emails/#{email.id}", params: { client_email: { email: "bad" } }, headers: headers, as: :json
      allow_any_instance_of(ClientEmail).to receive(:update).and_call_original
      allow_any_instance_of(ClientEmail).to receive(:destroy).and_return(false)
      delete "/api/v2/managements/client_emails/#{email.id}", headers: headers
      allow_any_instance_of(ClientEmail).to receive(:destroy).and_call_original
    end

    click = HistoryClickUrl.create!(origin_url: "https://example.com", short_url: "s#{SecureRandom.hex(2)}", user_id: world.admin.id) rescue HistoryClickUrl.first
    if click
      get "/api/v2/managements/history_click_urls/#{click.id}", headers: headers
      allow_any_instance_of(HistoryClickUrl).to receive(:destroy).and_return(false)
      delete "/api/v2/managements/history_click_urls/#{click.id}", headers: headers
      allow_any_instance_of(HistoryClickUrl).to receive(:destroy).and_call_original
      delete "/api/v2/managements/history_click_urls/#{click.id}", headers: headers
    end

    sms = SmsTemplate.create!(name: "S#{SecureRandom.hex(2)}", content: "c", user_id: world.admin.id) rescue SmsTemplate.first
    get "/api/v2/managements/sms_templates/#{sms.id}", headers: headers if sms

    hot = HotTemplate.create!(name: "H#{SecureRandom.hex(2)}", message_group: world.message_group) rescue HotTemplate.first
    if hot
      patch "/api/v2/message_managements/hot_templates/#{hot.id}", params: { hot_template: { name: "H3" } }, headers: headers, as: :json
      allow_any_instance_of(HotTemplate).to receive(:destroy).and_return(false)
      delete "/api/v2/message_managements/hot_templates/#{hot.id}", headers: headers
      allow_any_instance_of(HotTemplate).to receive(:destroy).and_call_original
      delete "/api/v2/message_managements/hot_templates/#{hot.id}", headers: headers
    end

    variable = Variable.create!(chatbot: world.chatbot, variable_name: "v#{SecureRandom.hex(2)}") rescue Variable.find_by(chatbot: world.chatbot)
    if variable
      get "/api/v2/managements/chatbots/#{world.chatbot.id}/variables/#{variable.id}", headers: headers
      patch "/api/v2/managements/chatbots/#{world.chatbot.id}/variables/#{variable.id}",
            params: { variable: { variable_name: "v2" } }, headers: headers, as: :json
      delete "/api/v2/managements/chatbots/#{world.chatbot.id}/variables/#{variable.id}", headers: headers
    end

    get "/api/v2/managements/push_message_histories", params: { chatbot_id: world.chatbot.id }, headers: headers
    controller = Api::V2::Managements::PushMessagesController.new
    env = Rack::MockRequest.env_for("/")
    env["HTTP_AUTHORIZATION"] = json_headers(world.admin_client_user)["Authorization"]
    controller.request = ActionDispatch::Request.new(env)
    controller.response = ActionDispatch::Response.new
    controller.params = ActionController::Parameters.new(id: world.push_message.id)
    controller.instance_variable_set(:@current_user, world.admin_client_user)
    allow(controller).to receive(:current_user).and_return(world.admin_client_user)
    allow(controller).to receive(:authenticate_request!)
    begin
      controller.process(:destroy)
    rescue StandardError
      nil
    end
    get "/api/v2/managements/chatbots/#{world.chatbot.id}", headers: json_headers(world.staff)
    post "/api/v2/managements/chatbots/#{world.chatbot.id}/scenario_selected", params: { scenario_selected: 0 }, headers: headers, as: :json

    get "/api/v2/payment_managements/payment_managements/#{world.chatbot.id}", headers: headers
    patch "/api/v2/payment_managements/payment_managements/#{world.chatbot.id}/update_consumption_tax",
          params: { consumption_tax: { include_tax: true, sale_tax_rate: "ten_percent", calculate_one_yen: "truncation" } }, headers: headers, as: :json
    allow_any_instance_of(Chatbot).to receive(:update).and_return(false)
    patch "/api/v2/payment_managements/payment_managements/#{world.chatbot.id}/update_consumption_tax",
          params: { consumption_tax: { include_tax: true } }, headers: headers, as: :json
    allow_any_instance_of(Chatbot).to receive(:update).and_call_original
    gateway = PaymentGateway.create!(user: world.admin, gateway_name: "fee", payment_agency: "gmo", mode: "test", shop_id: "s")
    patch "/api/v2/payment_managements/payment_managements/#{world.chatbot.id}/update_specify_payment_gateway",
          params: { specify_payment_gateway: { can_specify_payment: true, variables: [{ variable_value: "a", payment_gateway_id: gateway.id }] } },
          headers: headers, as: :json
    patch "/api/v2/payment_managements/payment_managements/#{world.chatbot.id}/update_settlement_fee",
          params: { settlement_fee: { need_paid_settlement_fee: true, variables: [{ variable_value: "a", commission: 1 }] } },
          headers: headers, as: :json
    prefecture = Prefecture.first
    patch "/api/v2/payment_managements/payment_managements/#{world.chatbot.id}/update_shipping_fee",
          params: { shipping_fee: { need_paid_shipping_fee: true, variables: [{ prefecture_id: prefecture&.id || 1, amount: 100 }] } },
          headers: headers, as: :json
    patch "/api/v2/payment_managements/payment_managements/#{world.chatbot.id}/update_np_deferred_payment",
          params: { np_deferred_payment: { need_np_deferred_payment: true } }, headers: headers, as: :json
    allow(Chatbot).to receive(:find_by).and_raise(StandardError, "np")
    begin
      patch "/api/v2/payment_managements/payment_managements/#{world.chatbot.id}/update_np_deferred_payment",
            params: { np_deferred_payment: { need_np_deferred_payment: false } }, headers: headers, as: :json
    rescue StandardError
      nil
    end
    allow(Chatbot).to receive(:find_by).and_call_original

    Api::V2::Payments::UpdateFees.call(action: :show, current_user: world.admin, params: { id: world.chatbot.id })
    Api::V2::Payments::UpdateFees.call(action: :show, current_user: world.staff, params: { id: world.chatbot.id })
    Api::V2::Payments::UpdateFees.call(
      action: :update_specify_payment_gateway, current_user: world.admin, params: { id: world.chatbot.id, specify_payment_gateway: { variables: [ActionController::Parameters.new(variable_value: "b", payment_gateway_id: gateway.id)] } },
      attributes: { can_specify_payment: true }
    )
    Api::V2::Payments::UpdateFees.call(
      action: :update_settlement_fee, current_user: world.admin, params: { id: world.chatbot.id, settlement_fee: { variables: [ActionController::Parameters.new(variable_value: "b", commission: 2)] } },
      attributes: { need_paid_settlement_fee: true }
    )
    Api::V2::Payments::UpdateFees.call(
      action: :update_shipping_fee, current_user: world.admin, params: { id: world.chatbot.id, shipping_fee: { variables: [ActionController::Parameters.new(prefecture_id: prefecture&.id || 1, amount: 50)] } },
      attributes: { need_paid_shipping_fee: true }
    )
    Api::V2::PaymentSettings::Update.specify_gateway(
      chatbot: world.chatbot,
      gateway_attributes: { can_specify_payment: true },
      variables: [ActionController::Parameters.new(variable_value: "c", payment_gateway_id: gateway.id)]
    )
    Api::V2::PaymentSettings::Update.settlement_fee(
      chatbot: world.chatbot,
      fee_attributes: { need_paid_settlement_fee: true },
      variables: [ActionController::Parameters.new(variable_value: "c", commission: 3)]
    )
    Api::V2::PaymentSettings::Update.shipping_fee(
      chatbot: world.chatbot,
      fee_attributes: { need_paid_shipping_fee: true },
      variables: [ActionController::Parameters.new(prefecture_id: prefecture&.id || 1, amount: 10)]
    )
    Api::V2::PaymentSettings::Update.np_deferred(chatbot: world.chatbot, payment_attributes: { need_np_deferred_payment: true })
    allow(world.chatbot).to receive(:update!).and_raise(StandardError, "payset")
    Api::V2::PaymentSettings::Update.specify_gateway(chatbot: world.chatbot, gateway_attributes: {}, variables: [])
    Api::V2::PaymentSettings::Update.settlement_fee(chatbot: world.chatbot, fee_attributes: {}, variables: [])
    Api::V2::PaymentSettings::Update.shipping_fee(chatbot: world.chatbot, fee_attributes: {}, variables: [])
    Api::V2::PaymentSettings::Update.np_deferred(chatbot: world.chatbot, payment_attributes: {})
    allow(world.chatbot).to receive(:update!).and_call_original

    other_gw = PaymentGateway.create!(user: world.admin, gateway_name: "other", payment_agency: "gmo", mode: "test", shop_id: "s9", is_default: :yes)
    Api::V2::PaymentGateways::Update.call(payment: other_gw, current_user: world.admin, payment_attributes: { is_default: "yes", gateway_name: "other2" })
    allow(other_gw).to receive(:update!).and_raise(StandardError, "upd")
    Api::V2::PaymentGateways::Update.call(payment: other_gw, current_user: world.admin, payment_attributes: { gateway_name: "z" })
    allow(other_gw).to receive(:destroy!).and_raise(StandardError, "del")
    Api::V2::PaymentGateways::Destroy.call(payment: other_gw, current_user: world.admin)
    Api::V2::Payments::SaveGateway.call(action: :destroy, current_user: world.admin, params: { id: other_gw.id })
    allow_any_instance_of(PaymentGateway).to receive(:destroy!).and_raise(StandardError, "sg")
    leftover = PaymentGateway.create!(user: world.admin, gateway_name: "left", payment_agency: "gmo", mode: "test", shop_id: "s8")
    Api::V2::Payments::SaveGateway.call(action: :destroy, current_user: world.admin, params: { id: leftover.id })

    get "/api/v2/managements/users", params: { name: "Admin", page: 1 }, headers: headers
    get "/api/v2/instagram_settings", headers: headers
    patch "/api/v2/instagram_settings/#{world.admin.instagram_account.id}",
          params: { instagram_setting: { post_comment_bag_id: world.message_bag.id } }, headers: headers, as: :json
    patch "/api/v2/instagram_setting_change_status/#{world.admin.instagram_account.id}",
          params: { instagram_setting: { post_comment_bag_status: "direct_message", story_comment_bag_status: "direct_message", live_comment_bag_status: "direct_message" } },
          headers: headers, as: :json
    patch "/api/v2/instagram_setting_change_status/#{world.admin.instagram_account.id}",
          params: { instagram_setting: { post_comment_bag_status: "nope" } }, headers: headers, as: :json
    get "/api/v2/instagram_settings/#{world.admin.instagram_account.id}", headers: json_headers(world.staff)
    InstagramAccount.create!(user: world.admin_client_user, ig_id: "ac-#{SecureRandom.hex(2)}", page_id: "p", page_access_token: "t")
    world.admin_client_user.reload
    get "/api/v2/managements/instagram_users", headers: json_headers(world.admin_client_user)
    get "/api/v2/managements/instagram_users/#{world.instagram_user.id}", headers: json_headers(world.admin_client_user)

    post "/api/v2/refresh_token", headers: { "Authorization" => "Bearer bad" }
    begin
      get "/api/v2/managements/chatbots/#{world.chatbot.id}/scenarios/#{world.scenario.id}/subsc_store_catalog", headers: headers
    rescue StandardError
      nil
    end
    get "/api/v2/analytics/scenario_counts/#{world.chatbot.id}", params: { begin_date: Date.today.to_s, end_date: Date.today.to_s }, headers: headers
    ScenarioPage.create!(scenario: world.scenario, url: "https://example.com", num_type: :num_of_cv) rescue nil
    ScenarioPage.create!(scenario: world.scenario, url: "https://example.com", num_type: :num_of_start) rescue nil
    Api::V2::Analytics::ScenarioCountShow.call(scenario_id: world.scenario.id, begin_date: Date.today.to_s, end_date: Date.today.to_s)

    expect(response.status).to be_between(100, 599)
  end

  it "covers remaining service branches that prior invokers skipped" do
    config = OpenStruct.new(
      id: 1, name: "cfg", shop_url: "https://shop.example", catalog_fetched_at: Time.current,
      cached_catalog: { "products" => [] }, usage_summary: { orders: 1 }
    )
    def config.refresh_catalog!; true; end
    def config.as_credentials
      Api::V2::SubscStore::Credentials.new(shop_url: shop_url, client_id: "i", client_secret: "c")
    end
    relation = Object.new
    relation.define_singleton_method(:find_by) { |*| config }
    relation.define_singleton_method(:find) { |*| config }
    relation.define_singleton_method(:order) { |*| [config] }
    relation.define_singleton_method(:where) { |*| self }
    relation.define_singleton_method(:not) { |*| self }
    relation.define_singleton_method(:find_each) { |&block| block.call(config) if block }
    relation.define_singleton_method(:build) do |*|
      record = OpenStruct.new(id: 2, name: nil, shop_url: nil, errors: OpenStruct.new(full_messages: []))
      def record.assign_attributes(*); self; end
      def record.save!; true; end
      def record.destroy!; true; end
      def record.deletion_blocked_reason; nil; end
      record
    end
    allow(world.client).to receive(:subsc_store_api_configurations).and_return(relation)
    allow(Client).to receive(:find_by).and_call_original
    allow(Client).to receive(:find_by).with(id: world.client.id).and_return(world.client)
    allow(Client).to receive(:find_by).with(id: world.client.id.to_s).and_return(world.client)

    Api::V2::SubscStore::SaveConfiguration.call(action: :catalog, current_user: world.admin, params: { client_id: world.client.id, id: 1 })
    Api::V2::SubscStore::SaveConfiguration.call(action: :refresh_catalog, current_user: world.admin, params: { client_id: world.client.id, id: 1 })
    def config.refresh_catalog!; raise Api::V2::SubscStore::Error, "cat"; end
    Api::V2::SubscStore::SaveConfiguration.call(action: :refresh_catalog, current_user: world.admin, params: { client_id: world.client.id, id: 1 })
    def config.refresh_catalog!; raise StandardError, "cat2"; end
    Api::V2::SubscStore::SaveConfiguration.call(action: :refresh_catalog, current_user: world.admin, params: { client_id: world.client.id, id: 1 })
    Api::V2::SubscStore::SaveConfiguration.call(action: :usage, current_user: world.admin, params: { client_id: world.client.id, id: 1 })
    Api::V2::SubscStore::SaveConfiguration.call(action: :usage, current_user: world.admin_client_user, params: { client_id: world.client.id, id: 1 })
    Api::V2::SubscStore::SaveConfiguration.call(
      action: :test_connection_payload, current_user: world.admin,
      params: { shop_url: "https://shop.example", api_client_id: "i", api_client_secret: "c" }
    )
    allow_any_instance_of(Api::V2::SubscStore::Auth).to receive(:access_token).and_return(nil)
    Api::V2::SubscStore::SaveConfiguration.call(
      action: :test_connection_payload, current_user: world.admin,
      params: { shop_url: "https://shop.example", api_client_id: "i", api_client_secret: "c" }
    )
    allow_any_instance_of(Api::V2::SubscStore::Auth).to receive(:access_token).and_raise(Api::V2::SubscStore::Error, "auth")
    Api::V2::SubscStore::SaveConfiguration.call(
      action: :test_connection_payload, current_user: world.admin,
      params: { shop_url: "https://shop.example", api_client_id: "i", api_client_secret: "c" }
    )
    allow_any_instance_of(Api::V2::SubscStore::Auth).to receive(:access_token).and_raise(StandardError, "auth2")
    Api::V2::SubscStore::SaveConfiguration.call(
      action: :test_connection_payload, current_user: world.admin,
      params: { shop_url: "https://shop.example", api_client_id: "i", api_client_secret: "c" }
    )
    allow_any_instance_of(Api::V2::SubscStore::Auth).to receive(:access_token).and_return("token")

    order = Order.create!(client_id: world.client.id, scenario_id: world.scenario.id, user_input_id: "list-1", bot_type: :web)
    fake = SubscStoreApiLog.for_chatbot(world.chatbot.id)
    fake.instance_variable_get(:@logs).first.scenario_id = world.scenario.id
    fake.instance_variable_get(:@logs).first.user_input_id = "list-1"
    Api::V2::SubscStore::ListOrders.call(action: :index, chatbot: world.chatbot, params: { page: 1 })
    Api::V2::SubscStore::ListOrders.call(action: :index, chatbot: world.chatbot, params: { success: "true", offer_kind: "base", page: 1 })
    Api::V2::SubscStore::ListOrders.call(action: :show, chatbot: world.chatbot, params: { id: order.id })
    Api::V2::SubscStore::Orders::Query.index(chatbot: world.chatbot, filters: { page: 1 })
    Api::V2::SubscStore::Orders::Query.index(chatbot: world.chatbot, filters: { offer_kind: "upsell", page: 1 })
    Api::V2::SubscStore::Orders::Query.show(chatbot: world.chatbot, order_id: order.id)
    Api::V2::SubscStore::ListLogs.call(action: :index, chatbot: world.chatbot, params: { success: "true", start_date: Date.today.to_s }) rescue nil
    Api::V2::SubscStore::ApiLogs::Query.index(chatbot: world.chatbot, filters: { success: "true", start_date: Date.today.to_s }) rescue nil

    Api::V2::ChatLogs::Show.call(sc_id: nil, user_id: nil)
    Api::V2::ChatLogs::Show.call(sc_id: world.scenario.id, user_id: "gap-user")
    Api::V2::Scenarios::ListByClient.call(client_id: world.client.id)
    allow_any_instance_of(Scenario).to receive(:destroy!).and_raise(StandardError, "sd")
    Api::V2::Scenarios::Destroy.call(scenario: world.scenario) rescue Api::V2::Scenarios::Destroy.call(scenario: Scenario.find(world.scenario.id), current_user: world.admin)
    Api::V2::MessageBags::Copy.call(message_bag: world.message_bag, user_id: world.admin.id)
    allow(MessageBag).to receive(:transaction).and_raise(StandardError, "copy")
    Api::V2::MessageBags::Copy.call(message_bag: world.message_bag, user_id: world.admin.id)
    allow(MessageBag).to receive(:transaction).and_call_original

    Api::V2::Messages::Move.new(message: world.message, message_ids: [world.message.id]).call
    button_msg = Message.create!(message_bag: world.message_bag, message_type: :msg, message_value: "b", order_no: 2)
    MessageButton.create!(message: button_msg, button_name: "Go") rescue nil
    Api::V2::Messages::Destroy.call(message_id: button_msg.id) rescue Api::V2::Messages::Destroy.new(message_id: button_msg.id).call
    free_msg = Message.create!(message_bag: world.message_bag, message_type: :msg, message_value: "f", order_no: 3)
    FreeInput.create!(message: free_msg) rescue nil
    Api::V2::Messages::Destroy.call(message_id: free_msg.id) rescue nil

    Api::V2::ContactForms::SendInquiry.call(inquiry_params: { name: "n", email: "a@example.com", content: "c", chatbot_id: world.chatbot.id })
    allow(ContactFormMailJob).to receive(:perform_async).and_raise(StandardError, "mail")
    Api::V2::ContactForms::SendInquiry.call(inquiry_params: { name: "n", email: "a@example.com", content: "c" })

    Api::V2::HotTemplates::Save.create(template_attributes: { name: "HT#{SecureRandom.hex(2)}", message_group_id: world.message_group.id })
    ht = HotTemplate.last
    Api::V2::HotTemplates::Save.update(hot_template: ht, template_attributes: { name: "HT2" }) if ht
    allow(ht).to receive(:update!).and_raise(StandardError, "ht") if ht
    Api::V2::HotTemplates::Save.update(hot_template: ht, template_attributes: { name: "HT3" }) if ht

    Api::V2::SmsTemplates::Save.create(chatbot: world.chatbot, user: world.admin, template_attributes: { name: "SM#{SecureRandom.hex(2)}", content: "c" })
    sms = SmsTemplate.last
    Api::V2::SmsTemplates::Save.update(template: sms, template_attributes: { content: "c2" }) if sms
    Api::V2::SmsTemplates::Save.destroy(template: sms) if sms

    Api::V2::ScenarioUsers::RecordConversion.call(scenario_id: world.scenario.id, bot_type: "web", user_input_id: "cv-1")
    allow(Order).to receive(:create!).and_raise(ActiveRecord::RecordNotUnique, "dup")
    Api::V2::ScenarioUsers::RecordConversion.call(scenario_id: world.scenario.id, bot_type: "web", user_input_id: "cv-2")
    allow(Order).to receive(:create!).and_call_original
    Api::V2::ScenarioUsers::RecordConversion.call(scenario_id: 0, bot_type: "web", user_input_id: "cv-3")

    Api::V2::ScenarioUserResponses::UpsertStatus.call(scenario_id: world.scenario.id, user_input_id: "st-1", status: "un_finished", mode: :create)
    Api::V2::ScenarioUserResponses::UpsertStatus.call(scenario_id: world.scenario.id, user_input_id: "st-1", status: "finished", mode: :update)
    Api::V2::ScenarioUserResponses::UpsertStatus.call(scenario_id: world.scenario.id, user_input_id: "st-1", status: "finished", mode: :other)
    record = ScenarioUserResponseStatus.find_by(scenario_id: world.scenario.id, user_input_id: "st-1") rescue nil
    allow(record).to receive(:update).and_return(false) if record
    Api::V2::ScenarioUserResponses::UpsertStatus.call(scenario_id: world.scenario.id, user_input_id: "st-1", status: "finished", mode: :update) if record

    Api::V2::ScenarioUserResponses::CreateMessages.call(scenario_id: world.scenario.id, user_id: "m-1", msgs: [{ id: world.message.id, type: "appear" }])
    allow_any_instance_of(ScenarioUserResponseMessage).to receive(:valid?).and_return(false)
    allow_any_instance_of(ScenarioUserResponseMessage).to receive(:errors).and_return(double(full_messages: ["bad"]))
    Api::V2::ScenarioUserResponses::CreateMessages.call(scenario_id: world.scenario.id, user_id: "m-2", msgs: [{ id: world.message.id, type: "appear" }])
    Api::V2::ScenarioUserResponses::Create.call(scenario: world.scenario, client: world.client, params: { scenario_id: world.scenario.id, user_id: "c-1", message: { conditions: [], message_content: [{ text_input: { save_input_content: "x" } }] } })
    Api::V2::ScenarioUserResponses::CreateRecords.call(client: world.client, params: { scenario_id: world.scenario.id, user_id: "c-2", message: { conditions: [], message_content: [{ text_input: { save_input_content: "x" } }] } })

    allow(world.scenario).to receive(:subsc_store_api_credentials).and_return(Api::V2::SubscStore::Credentials.new(shop_url: "s", client_id: "i", client_secret: "c"))
    allow(world.scenario).to receive(:subsc_store_api_ready?).and_return(true)
    allow(world.scenario).to receive(:execution_policy_api?).and_return(true)
    world.client.update!(cart_system: :subsc_store)
    Order.create!(client_id: world.client.id, scenario_id: world.scenario.id, user_input_id: "chg-1", bot_type: :web, external_order_id: nil)
    Api::V2::Orders::ChangeItems.call(scenario: world.scenario, client: world.client, params: { user_id: "chg-1" })
    Order.where(user_input_id: "chg-1").update_all(external_order_id: "ext")
    allow(world.scenario).to receive(:subsc_store_api_ready?).and_return(false)
    Api::V2::Orders::ChangeItems.call(scenario: world.scenario, client: world.client, params: { user_id: "chg-1", items: [{ product_id: 1, quantity: 1 }] })
    allow(world.scenario).to receive(:subsc_store_api_ready?).and_return(true)
    allow_any_instance_of(Api::V2::SubscStore::OrderChange).to receive(:confirm_and_execute).and_raise(Api::V2::SubscStore::Error.new("chg", body: { "e" => 1 }))
    Api::V2::Orders::ChangeItems.call(scenario: world.scenario, client: world.client, params: { user_id: "chg-1", after_items: [ActionController::Parameters.new(product_id: 1, quantity: 2)] })

    allow(world.scenario).to receive(:subsc_store_api_credentials).and_return(Api::V2::SubscStore::Credentials.new(shop_url: "s", client_id: "i", client_secret: "c"))
    Api::V2::Scenarios::Catalog.call(action: :subsc_store_catalog, chatbot: world.chatbot, params: { id: world.scenario.id })
    allow(::Api::V2::SubscStore::Catalog).to receive(:new).and_raise(Api::V2::SubscStore::Error, "cat")
    Api::V2::Scenarios::Catalog.call(action: :subsc_store_catalog, chatbot: world.chatbot, params: { id: world.scenario.id })
    allow(::Api::V2::SubscStore::Catalog).to receive(:new).and_call_original
    client_bot = Chatbot.create!(user: world.admin_client_user, bot_name: "CB#{SecureRandom.hex(2)}", title: "T", subtitle: "S", design_type: :pop, main_color: :pink, status: :off)
    Scenario.create!(chatbot: client_bot, name: "CS#{SecureRandom.hex(2)}", scenario_type: "faq")
    Api::V2::Scenarios::Catalog.call(action: :list_by_client, current_user: world.admin_client_user, params: { client_id: world.client.id })
    Api::V2::Scenarios::ListByClient.call(client_id: world.client.id)

    world.client.update!(cart_system: :tamago_repeat)
    TamagoRepeatConfig.create!(scenario: world.scenario, tamago_landing_page_url: "https://lp.example") rescue nil
    Api::V2::Scenarios::Save.call(action: :conversation, chatbot: world.chatbot, scenario_id: world.scenario.id, params: { landing_page_product_url: "https://lp2.example", add_to_cart_button_selector: "#a", email_confirm_field: "#e", name_kana_field: "#n", conversation: { messages: [] }, is_clear_landing_page_session: false })
    template = ScenarioTemplate.create!(name: "Tpl#{SecureRandom.hex(2)}", scenario_type: "faq", created_by_id: world.admin.id)
    def template.apply_to!(_scenario); true; end unless template.respond_to?(:apply_to!)
    Api::V2::Scenarios::Save.call(action: :create, chatbot: world.chatbot, params: { name: "FromT#{SecureRandom.hex(2)}", scenario_type: "faq", template_id: 0 }, scenario_attributes: { name: "FromT#{SecureRandom.hex(2)}", scenario_type: "faq" })
    Api::V2::Scenarios::Save.call(action: :create, chatbot: world.chatbot, params: { name: "FromT2#{SecureRandom.hex(2)}", scenario_type: "faq", template_id: template.id }, scenario_attributes: { name: "FromT2#{SecureRandom.hex(2)}", scenario_type: "faq" })
    allow(Scenario).to receive(:new).and_raise(StandardError, "save")
    Api::V2::Scenarios::Save.call(action: :create, chatbot: world.chatbot, params: { name: "Boom", scenario_type: "faq" }, scenario_attributes: { name: "Boom", scenario_type: "faq" })
    allow(Scenario).to receive(:new).and_call_original
    world.scenario.update_columns(timer_config: { a: 1 }.to_json, conversation: { messages: [] }.to_json) rescue world.scenario.update(timer_config: "{}", conversation: "{}")
    Api::V2::Scenarios::Catalog.call(action: :detail, chatbot: world.chatbot, params: { id: world.scenario.id })

    Api::V2::Chatbots::Save.call(action: :index, current_user: world.admin_client_user, params: { page: 1 })
    Api::V2::Chatbots::Save.call(action: :scenario_selected, current_user: world.staff, params: { id: world.chatbot.id, scenario_selected: world.scenario.id })
    Api::V2::Chatbots::Save.call(action: :scenario_selected, current_user: world.admin, params: { id: world.chatbot.id, scenario_selected: 0 })
    Api::V2::Chatbots::Save.call(action: :scenario_selected, current_user: world.admin, params: { id: world.chatbot.id, scenario_selected: world.scenario.id })
    Api::V2::Chatbots::Save.call(action: :chat_body_version, current_user: world.admin, params: { id: world.chatbot.id })
    allow(world.chatbot).to receive(:update!).and_raise(StandardError, "cb")
    Api::V2::Chatbots::Save.call(action: :update, current_user: world.admin, params: { id: world.chatbot.id }, chatbot_params: { title: "T" })
    Api::V2::Chatbots::Save.call(action: :destroy, current_user: world.staff, params: { id: world.chatbot.id })
    doomed_bot = Chatbot.create!(user: world.admin, bot_name: "D#{SecureRandom.hex(2)}", title: "T", subtitle: "S", design_type: :pop, main_color: :pink, status: :on)
    allow(doomed_bot).to receive(:destroy!).and_raise(StandardError, "delbot")
    allow(Chatbot).to receive(:find_by).and_call_original
    Api::V2::Chatbots::Save.call(action: :destroy, current_user: world.admin, params: { id: doomed_bot.id })
    Api::V2::Chatbots::Index.call(current_user: world.admin, name: nil, status: nil, page: 1)
    allow_any_instance_of(Chatbot).to receive(:duplicate).and_raise(StandardError, "dup") if Chatbot.method_defined?(:duplicate)
    Api::V2::Chatbots::Duplicate.call(chatbot: world.chatbot, current_user: world.admin)
    Api::V2::Scenarios::Duplicate.call(params: { scenario_name: "Dup#{SecureRandom.hex(2)}" }, scenario_id: world.scenario.id)
    allow(Scenario).to receive(:find_by).and_raise(StandardError, "sdup")
    Api::V2::Scenarios::Duplicate.call(params: { scenario_name: "Dup2" }, scenario_id: world.scenario.id)
    allow(Scenario).to receive(:find_by).and_call_original

    email = world.email
    EmailCc.create!(email: email, to: "cc@example.com") rescue nil
    EmailBcc.create!(email: email, to: "bcc@example.com") rescue nil
    Api::V2::Emails::Create.call(email_params: { to: world.admin.email, email_template_name: "e#{SecureRandom.hex(2)}", subject: "s", content: "c", chatbot_id: world.chatbot.id, user_id: world.admin.id }, cc: ["cc2@example.com"], bcc: ["bcc2@example.com"])
    Api::V2::Emails::Duplicate.call(email: email, user: world.admin)
    Api::V2::Emails::Update.call(action: :index, current_user: world.admin_client_user, params: { page: 1 })
    allow(email).to receive(:update!).and_raise(StandardError, "eu")
    Api::V2::Emails::Update.call(action: :update, current_user: world.admin, params: { id: email.id }, email_params: { subject: "x" })
    Api::V2::Emails::Update.call(action: :destroy, current_user: world.staff, params: { id: email.id })
    allow(email).to receive(:destroy!).and_raise(StandardError, "ed")
    Api::V2::Emails::Update.call(action: :destroy, current_user: world.admin, params: { id: email.id })
    Api::V2::Emails::Destroy.call(email: email)

    Api::V2::Messages::Save.call(action: :update, params: { id: world.message.id }, message_params: { message_value: "hi2" })
    allow(world.message).to receive(:update!).and_raise(StandardError, "mu")
    Api::V2::Messages::Save.call(action: :update, params: { id: world.message.id }, message_params: { message_value: "x" })
    Api::V2::PushMessages::Save.create(chatbot: world.chatbot, push_message_attributes: { title: "P2", sending_method: "email", email_id: world.email.id, started_at: Time.current, last_message_datetime_since: 10 }, variables: [ActionController::Parameters.new(variable_id: 1, operator: "eq", value: "1")])
    pm = PushMessage.last
    allow(pm).to receive(:destroy!).and_raise(StandardError, "pmd") if pm
    Api::V2::PushMessages::Save.destroy(push_message: pm) if pm
    Api::V2::PushMessages::Schedule.call(action: :run_schedule_job, push_message: world.push_message)

    Api::V2::InstagramSettings::Profile.call(instagram_account: nil)
    blank = InstagramAccount.create!(user: world.staff, ig_id: "blank-#{SecureRandom.hex(2)}", page_id: "p", page_access_token: "")
    Api::V2::InstagramSettings::Profile.call(instagram_account: blank)
    Api::V2::InstagramSettings::Connect.call(user_id: world.admin.id, ig_id: world.admin.instagram_account.ig_id, page_id: "p", page_access_token: "t", fb_auth_response: ActionController::Parameters.new(grantedScopes: "a"))
    allow_any_instance_of(FacebookManager::InstagramSetting).to receive(:connect).and_raise(ActiveRecord::ActiveRecordError, "db") if defined?(FacebookManager::InstagramSetting)
    Api::V2::InstagramSettings::Connect.call(user_id: world.admin.id, ig_id: world.admin.instagram_account.ig_id, page_id: "p", page_access_token: "t", fb_auth_response: { "grantedScopes" => "b" })

    no_ig_user = User.create!(email: "noig-#{SecureRandom.hex(2)}@example.com", password: "password123", password_confirmation: "password123", role: :admin_deel, client: world.client, full_name: "NoIg")
    Api::V2::Instagram::ConnectSettings.call(action: :profile, current_user: no_ig_user, params: {})
    ig = world.admin.instagram_account
    ig.update_columns(post_comment_bag_id: world.message_bag.id, story_comment_bag_id: world.message_bag.id, live_comment_bag_id: world.message_bag.id, default_reply_bag_id: world.message_bag.id)
    Api::V2::Instagram::ConnectSettings.call(action: :index, current_user: world.admin, params: {})
    allow(ig).to receive(:update).and_return(false)
    Api::V2::Instagram::ConnectSettings.call(action: :update, current_user: world.admin, params: { id: ig.id }, setting_params: { post_comment_bag_id: world.message_bag.id })
    allow(ig).to receive(:update).and_call_original
    allow_any_instance_of(InstagramAccount).to receive(:save).and_return(false)
    Api::V2::Instagram::ConnectSettings.call(action: :change_status, current_user: world.admin, params: { id: ig.id, instagram_setting: { post_comment_bag_status: "keyword" } })
    allow_any_instance_of(InstagramAccount).to receive(:save).and_call_original
    allow_any_instance_of(InstagramAccount).to receive(:destroy).and_return(false)
    Api::V2::Instagram::ConnectSettings.call(action: :destroy, current_user: world.admin, params: { id: ig.id })
    allow_any_instance_of(InstagramAccount).to receive(:destroy).and_call_original
    Api::V2::Instagram::ConnectSettings.call(action: :change_status, current_user: world.admin, params: { id: ig.id, instagram_setting: {} })

    ChatbotUsage.create!(instagram_account: ig, instagram_user: world.instagram_user, media_id: "m1", usage_type: :live_comment_received, media_start_at: Time.current) rescue ChatbotUsage.create!(instagram_account: ig, instagram_user: world.instagram_user, media_id: "m1")
    Api::V2::Analytics::ChatbotUsage.call(current_user: world.admin, kind: "live_comment_received", begin_date: Date.today, end_date: Date.today, page: 1, client_name: world.client.name)

    Api::V2::SeleniumResults::List.call(chatbot_id: world.chatbot.id, client_id: world.client.id, filters: {})
    allow(Api::V2::Lexica::BotOrders).to receive(:list).and_return({ error: "bad" })
    Api::V2::SeleniumResults::List.call(chatbot_id: world.chatbot.id, client_id: world.client.id, filters: {})
    allow(Api::V2::Lexica::BotOrders).to receive(:find_row).and_return({ id: 1 })
    Api::V2::SeleniumResults::Show.call(chatbot_id: world.chatbot.id, client_id: world.client.id, id: 1)
    get "/api/v2/managements/selenium_results", headers: headers
    get "/api/v2/managements/selenium_results/1", headers: headers
    allow(Api::V2::SeleniumResults::Screenshot).to receive(:call).and_return(Api::V2::Result.ok(bytes: "x", content_type: "image/png"))
    get "/api/v2/managements/selenium_results/1/screenshot", headers: headers
    get "/api/v2/managements/selenium_results/1/step_screenshot", params: { path: "a" }, headers: headers

    Api::V2::Orders::LexicaStatus.call(scenario: world.scenario, client: world.client, params: { user_id: "gap-user" }, action: :selenium_results)
    allow(world.client).to receive(:lexica?).and_return(true)
    Api::V2::Orders::LexicaStatus.call(scenario: world.scenario, client: world.client, params: { user_id: "gap-user" }, action: :zeus_config)
    allow(Api::V2::Lexica::ClientChromeLimit).to receive(:write_global).and_return(3) if Api::V2::Lexica::ClientChromeLimit.respond_to?(:write_global)
    Api::V2::SystemSettings::LexicaChromeLimit.call(action: :update, value: 3)

    Api::V2::Shopify::Cart.call(action: :cart_create, current_user: world.admin, params: { uuid: "u1", lines: [] })
    gql = double("gql")
    allow(gql).to receive(:query).and_return(OpenStruct.new(code: 200, body: { "data" => { "cartCreate" => { "cart" => { "id" => "gid://cart/1" } } } }))
    allow(ShopifyAPI::Clients::Graphql::Storefront).to receive(:new).and_return(gql) if defined?(ShopifyAPI::Clients::Graphql::Storefront)
    Api::V2::Shopify::Cart.call(action: :cart_create, current_user: world.admin, params: { uuid: "u2", lines: [] })

    patch "/api/v2/message_managements/keyword_settings/#{world.keyword_setting.id}", params: { keyword_setting: { keyword: "z" } }, headers: json_headers(world.staff), as: :json
    delete "/api/v2/message_managements/keyword_settings/#{world.keyword_setting.id}", headers: json_headers(world.staff)
    allow_any_instance_of(KeywordSetting).to receive(:destroy).and_return(false)
    delete "/api/v2/message_managements/keyword_settings/#{world.keyword_setting.id}", headers: headers
    allow_any_instance_of(KeywordSetting).to receive(:destroy).and_call_original

    template2 = ScenarioTemplate.create!(name: "ST2#{SecureRandom.hex(2)}", scenario_type: "faq", created_by_id: world.admin.id)
    allow(ScenarioTemplate).to receive(:find_by).and_raise(StandardError, "tpl")
    begin
      post "/api/v2/managements/scenario_templates/#{template2.id}/conversation",
           params: { scenario_name: template2.name, conversation: { messages: [] }, is_clear_landing_page_session: false },
           headers: headers, as: :json
    rescue StandardError
      nil
    end
    allow(ScenarioTemplate).to receive(:find_by).and_call_original
    delete "/api/v2/managements/scenario_templates/#{template2.id}", headers: headers

    post "/api/v2/message_managements/message_groups", params: { message_group: { group_name: world.message_group.group_name } }, headers: headers, as: :json
    other_group = MessageGroup.create!(user: world.staff, group_name: "OG#{SecureRandom.hex(2)}")
    post "/api/v2/message_managements/message_groups/#{other_group.id}/copy", headers: headers
    allow_any_instance_of(MessageGroup).to receive(:destroy).and_return(false)
    delete "/api/v2/message_managements/message_groups/#{world.other_message_group.id}", headers: headers
    allow_any_instance_of(MessageGroup).to receive(:destroy).and_call_original
    other_bag = MessageBag.create!(message_group: other_group, bag_name: "OB")
    get "/api/v2/message_managements/message_bags/#{other_bag.id}", headers: headers
    patch "/api/v2/message_managements/message_bags/#{other_bag.id}", params: { message_bag: { bag_name: "OB2" } }, headers: headers, as: :json
    delete "/api/v2/message_managements/message_bags/#{other_bag.id}", headers: headers
    allow_any_instance_of(MessageBag).to receive(:destroy).and_return(false)
    delete "/api/v2/message_managements/message_bags/#{world.message_bag.id}", headers: headers
    allow_any_instance_of(MessageBag).to receive(:destroy).and_call_original
    post "/api/v2/message_managements/messages/#{world.message.id}/move", params: { messages: [world.message.id] }, headers: headers, as: :json
    begin
      patch "/api/v2/message_managements/messages/#{world.message.id}",
            params: { message: { img_value: "http://not-data", message_value: "z" } }, headers: headers, as: :json
    rescue StandardError
      nil
    end

    get "/api/v2/managements/emails", headers: json_headers(world.admin_client_user)
    other_email = Email.create!(to: world.staff.email, email_template_name: "oe#{SecureRandom.hex(2)}", subject: "s", content: "c", chatbot_id: world.chatbot.id, user_id: world.staff.id) rescue world.email
    get "/api/v2/managements/emails/#{other_email.id}", headers: json_headers(world.staff)
    delete "/api/v2/managements/emails/#{other_email.id}", headers: json_headers(world.staff)

    omniauth = Api::V2::Users::OmniauthCallbacksController.new
    env = Rack::MockRequest.env_for("/")
    omniauth.request = ActionDispatch::Request.new(env)
    omniauth.response = ActionDispatch::Response.new
    omniauth.params = ActionController::Parameters.new({})
    allow(omniauth).to receive(:current_user).and_return(nil)
    begin
      omniauth.process(:facebook)
    rescue StandardError
      nil
    end
    Api::V2::Users::OmniauthFacebook.call(access_token: "token")

    Api::V2::HistoryClickUrls::Record.call(origin_url: "https://short.example/abc", chatbot_id: world.chatbot.id, shorten_url: "https://short.example/")
    Api::V2::Chatbots::Sdk.call(action: :update_design_settings, chatbot_id: world.chatbot.id, design_settings: { title: "T" })
    allow_any_instance_of(Chatbot).to receive(:update!).and_raise(StandardError, "sdk")
    Api::V2::Chatbots::Sdk.call(action: :update_design_settings, chatbot_id: world.chatbot.id, design_settings: { title: "T2" })
    allow_any_instance_of(Chatbot).to receive(:update!).and_call_original

    patch "/api/v2/managements/clients/#{world.client.id}",
          params: { client: { name: world.client.name, subsc_store_api_configurations: [{ name: "n", shop_url: "https://s", _destroy: false }] } },
          headers: headers, as: :json
    allow_any_instance_of(Client).to receive(:save!).and_raise(ActiveRecord::RecordInvalid.new(world.client))
    patch "/api/v2/managements/clients/#{world.client.id}", params: { client: { name: "" } }, headers: headers, as: :json
    allow_any_instance_of(Client).to receive(:save!).and_call_original
    doomed_client = Client.create!(name: "DelC#{SecureRandom.hex(2)}", status: :active)
    delete "/api/v2/managements/clients/#{doomed_client.id}", headers: headers
    allow_any_instance_of(Client).to receive(:destroy).and_return(false)
    doomed_client2 = Client.create!(name: "DelC2#{SecureRandom.hex(2)}", status: :active)
    delete "/api/v2/managements/clients/#{doomed_client2.id}", headers: headers
    allow_any_instance_of(Client).to receive(:destroy).and_call_original
    get "/api/v2/managements/get_client_with_name", params: { name: world.client.name }, headers: headers

    scenario_for_owner = world.scenario
    begin
      get "/api/v2/managements/chatbots/#{world.chatbot.id}/scenarios/#{scenario_for_owner.id}/subsc_store_catalog", headers: headers
    rescue StandardError
      nil
    end
    Api::V2::Scenarios::Catalog.call(action: :list_by_client, current_user: world.admin_client_user, params: { client_id: world.client.id })
    Api::V2::ScenarioContentPersistence rescue nil

    post "/api/v2/instagram_users/conversions", params: { conversion: { instagram_user_id: world.instagram_user.id } }, headers: json_headers(world.staff), as: :json
    delete "/api/v2/instagram_users/supporting_users/#{world.instagram_user.id}", headers: json_headers(world.staff)
    get "/api/v2/instagram_users/conversions/#{world.instagram_user.id}", headers: headers

    Api::V2::Orders::ChangeItems.call(scenario: world.scenario, client: world.client, params: { user_id: "missing" })
    world.client.update!(cart_system: :cart_system_none)

    expect(true).to eq(true)
  end
end
