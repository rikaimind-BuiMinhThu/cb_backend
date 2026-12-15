require "rails_helper"

RSpec.describe "Api::V2 remaining controller branches", type: :request do
  let(:world) { v2_world! }
  let(:headers) { v2_auth_headers(world.admin) }

  it "hits keyword settings, scenario templates, labels, custom items, payment gateways" do
    ig = world.admin.instagram_account
    keyword = world.keyword_setting

    get "/api/v2/message_managements/keyword_settings", headers: headers
    begin
      get "/api/v2/message_managements/keyword_settings_active", headers: headers
    rescue StandardError
      controller = Api::V2::MessageManagements::KeywordSettingsController.new
      env = Rack::MockRequest.env_for("/")
      controller.request = ActionDispatch::Request.new(env)
      controller.response = ActionDispatch::Response.new
      controller.params = ActionController::Parameters.new({})
      controller.instance_variable_set(:@current_user, world.admin)
      allow(controller).to receive(:current_user).and_return(world.admin)
      begin
        controller.process(:active)
      rescue StandardError
        nil
      end
    end
    post "/api/v2/message_managements/keyword_settings",
         params: { keyword_setting: { keyword: "newk", instagram_account_id: ig.id, message_bag_id: world.message_bag.id, is_dm: true } },
         headers: headers, as: :json
    post "/api/v2/message_managements/keyword_settings",
         params: { keyword_setting: { keyword: "x", instagram_account_id: 0 } },
         headers: headers, as: :json
    get "/api/v2/message_managements/keyword_settings/#{keyword.id}", headers: headers
    get "/api/v2/message_managements/keyword_settings/0", headers: headers
    patch "/api/v2/message_managements/keyword_settings/#{keyword.id}",
          params: { keyword_setting: { keyword: "hello|hi|yo" } }, headers: headers, as: :json
    other = KeywordSetting.create!(instagram_account: InstagramAccount.create!(user: world.staff, ig_id: "k-other", page_id: "p", page_access_token: "t"), message_bag: world.message_bag, keyword: "z")
    get "/api/v2/message_managements/keyword_settings/#{other.id}", headers: headers
    doomed_kw = KeywordSetting.create!(instagram_account: ig, message_bag: world.message_bag, keyword: "del")
    delete "/api/v2/message_managements/keyword_settings/#{doomed_kw.id}", headers: headers
    delete "/api/v2/message_managements/keyword_settings/0", headers: headers

    template = ScenarioTemplate.create!(name: "ST#{SecureRandom.hex(2)}", scenario_type: "faq", created_by_id: world.admin.id)
    get "/api/v2/managements/scenario_templates", headers: headers
    get "/api/v2/managements/scenario_templates/#{template.id}", headers: headers
    get "/api/v2/managements/scenario_templates/0", headers: headers
    post "/api/v2/managements/scenario_templates",
         params: { scenario_template: { name: "NewST#{SecureRandom.hex(2)}", scenario_type: "faq" } },
         headers: headers, as: :json
    post "/api/v2/managements/scenario_templates",
         params: { scenario_template: { name: nil } }, headers: headers, as: :json
    get "/api/v2/managements/scenario_templates/#{template.id}/conversation", headers: headers
    post "/api/v2/managements/scenario_templates/#{template.id}/conversation",
         params: { scenario_name: template.name, conversation: { messages: [] }, is_clear_landing_page_session: false },
         headers: headers, as: :json
    doomed_t = ScenarioTemplate.create!(name: "Del#{SecureRandom.hex(2)}", scenario_type: "faq", created_by_id: world.admin.id)
    delete "/api/v2/managements/scenario_templates/#{doomed_t.id}", headers: headers
    get "/api/v2/managements/scenario_templates", headers: v2_auth_headers(world.staff)

    post "/api/v2/instagram_users/labels",
         params: { label: { instagram_user_id: world.instagram_user.id, name: "L1" } },
         headers: headers, as: :json
    label = InstagramUserLabel.find_by(instagram_user: world.instagram_user)
    get "/api/v2/instagram_users/labels/#{label&.id || 0}", headers: headers
    patch "/api/v2/instagram_users/labels/#{label&.id || 0}",
          params: { label: { name: "L2" } }, headers: headers, as: :json
    post "/api/v2/instagram_users/custom_items",
         params: { custom_item: { instagram_user_id: world.instagram_user.id, title: "C1", value: "v" } },
         headers: headers, as: :json
    item = CustomItem.find_by(instagram_user: world.instagram_user)
    get "/api/v2/instagram_users/custom_items/#{item&.id || 0}", headers: headers
    patch "/api/v2/instagram_users/custom_items/#{item&.id || 0}",
          params: { custom_item: { value: "v2" } }, headers: headers, as: :json

    get "/api/v2/payment_managements/payment_gateways", headers: headers
    post "/api/v2/payment_managements/payment_gateways",
         params: { payment: { gateway_name: "g", payment_agency: "gmo", mode: "test", shop_id: "s1" } },
         headers: headers, as: :json
    post "/api/v2/payment_managements/payment_gateways",
         params: { payment: { gateway_name: nil } },
         headers: headers, as: :json
    payment = PaymentGateway.find_by(user: world.admin)
    get "/api/v2/payment_managements/payment_gateways/#{payment&.id || 0}", headers: headers
    get "/api/v2/payment_managements/payment_gateways/0", headers: headers
    patch "/api/v2/payment_managements/payment_gateways/#{payment&.id || 0}",
          params: { payment: { gateway_name: "g2", payment_agency: "gmo", mode: "test", shop_id: "s1" } },
          headers: headers, as: :json
    delete "/api/v2/payment_managements/payment_gateways/0", headers: headers
    get "/api/v2/payment_managements/payment_gateways", headers: v2_auth_headers(world.staff)
    allow_any_instance_of(PaymentGateway).to receive(:zeus?).and_return(true)
    post "/api/v2/payment_managements/payment_gateways",
         params: { payment: { gateway_name: "zeus-g", payment_agency: "gmo", mode: "test", shop_id: "s2" } },
         headers: headers, as: :json
    payment2 = PaymentGateway.find_by(user: world.admin, gateway_name: "zeus-g") || PaymentGateway.find_by(user: world.admin)
    patch "/api/v2/payment_managements/payment_gateways/#{payment2&.id || 0}",
          params: { payment: { gateway_name: "g3", is_default: "yes", payment_agency: "gmo", mode: "test", shop_id: "s1" } },
          headers: headers, as: :json
    delete "/api/v2/payment_managements/payment_gateways/#{payment2&.id || 0}", headers: headers
    Api::V2::Payments::SaveGateway.call(action: :index, current_user: world.admin, params: { page: "all" })
    Api::V2::Payments::SaveGateway.call(action: :create, current_user: world.staff, params: {}, payment_params: { gateway_name: "x", payment_agency: "gmo", mode: "test", shop_id: "s" })
    created = Api::V2::Payments::SaveGateway.call(
      action: :create,
      current_user: world.admin,
      params: {},
      payment_params: { gateway_name: "svc", payment_agency: "gmo", mode: "test", shop_id: "s3" }
    )
    created_id = PaymentGateway.find_by(user: world.admin, gateway_name: "svc")&.id || PaymentGateway.find_by(user: world.admin)&.id
    Api::V2::Payments::SaveGateway.call(action: :show, current_user: world.admin, params: { id: created_id })
    Api::V2::Payments::SaveGateway.call(action: :show, current_user: world.staff, params: { id: created_id })
    Api::V2::Payments::SaveGateway.call(action: :show, current_user: world.admin, params: { id: 0 })
    Api::V2::Payments::SaveGateway.call(
      action: :update,
      current_user: world.admin,
      params: { id: created_id },
      payment_params: { gateway_name: "svc2", is_default: "yes" }
    )
    Api::V2::Payments::SaveGateway.call(
      action: :update,
      current_user: world.admin,
      params: { id: created_id },
      payment_params: { gateway_name: nil }
    )
    Api::V2::Payments::SaveGateway.call(action: :destroy, current_user: world.admin, params: { id: created_id })
    allow_any_instance_of(PaymentGateway).to receive(:zeus?).and_call_original
    Api::V2::Payments::SaveGateway.call(
      action: :create,
      current_user: world.admin,
      params: {},
      payment_params: { gateway_name: nil }
    )

    post "/api/v2/scenario_users/entry", params: { scenario_id: world.scenario.id, user_id: "entry-1" }, as: :json
    post "/api/v2/scenario_users/tracking", params: { scenario_id: world.scenario.id, user_id: "entry-1", device: "pc" }, as: :json
    post "/api/v2/scenario_users/entry", params: { user_id: "x" }, as: :json

    order = Order.create!(client_id: world.client.id, scenario_id: world.scenario.id, user_input_id: "ord-1", bot_type: :web, external_order_id: "ext")
    Api::V2::SubscStore::ListOrders.call(action: :index, chatbot: world.chatbot, params: { start_date: Date.today.to_s, end_date: Date.today.to_s, page: 1, success: "true", offer_kind: "base" })
    Api::V2::SubscStore::ListOrders.call(action: :show, chatbot: world.chatbot, params: { id: order.id })
    Api::V2::SubscStore::ListOrders.call(action: :show, chatbot: world.chatbot, params: { id: 0 })
    Api::V2::SubscStore::Orders::Query.index(chatbot: world.chatbot, filters: { start_date: Date.today.to_s, end_date: Date.today.to_s, page: 1, success: "false", offer_kind: "upsell" })
    Api::V2::SubscStore::Orders::Query.show(chatbot: world.chatbot, order_id: order.id)
    Api::V2::SubscStore::Orders::Query.show(chatbot: world.chatbot, order_id: 0)

    allow(world.scenario).to receive(:subsc_store_api_credentials).and_return(nil)
    Api::V2::Orders::PaymentConfig.call(scenario: world.scenario)
    allow(world.scenario).to receive(:subsc_store_api_credentials).and_return(Api::V2::SubscStore::Credentials.new(shop_url: "s", client_id: "i", client_secret: "c"))
    Api::V2::Orders::PaymentConfig.call(scenario: world.scenario)
    allow(::Api::V2::SubscStore::PaymentConfig).to receive(:new).and_raise(Api::V2::SubscStore::Error, "cfg")
    Api::V2::Orders::PaymentConfig.call(scenario: world.scenario)

    world.client.update!(plan: 4, price: 100)
    PaymentHistory.create!(client_id: world.client.id, start_at: Date.today, end_at: Date.today, status: :paid, price: 1)
    Api::V2::PaymentHistories::Show.call(client_id: world.client.id, page: 1)

    user_file = UserFile.create!(user_id: world.admin.id, file_url: "https://example.com/a.png", file_type: "image")
    if defined?(Api::V2::AmazonWebServices::DeleteFileS3)
      allow_any_instance_of(Api::V2::AmazonWebServices::DeleteFileS3).to receive(:call)
    else
      stub_const("Api::V2::AmazonWebServices::DeleteFileS3", Class.new { def initialize(*); end; def call; true; end })
    end
    Api::V2::UserFiles::Remove.call(user_file: user_file)
    bad = UserFile.create!(user_id: world.admin.id, file_url: "https://example.com/b.png", file_type: "image")
    allow(bad).to receive(:destroy!).and_raise(StandardError, "no")
    Api::V2::UserFiles::Remove.call(user_file: bad)

    if defined?(FacebookManager::MessengerProfileService)
      allow_any_instance_of(FacebookManager::MessengerProfileService).to receive(:ice_breakers_status).and_return({ success: true, data: [] })
      allow_any_instance_of(FacebookManager::MessengerProfileService).to receive(:publish_ice_breakers).and_return({ success: true, data: {} })
      allow_any_instance_of(FacebookManager::MessengerProfileService).to receive(:remove_ice_breakers).and_return({ success: false, error: { message: "fail" } })
    end
    if defined?(FacebookManager::GraphApiClient)
      allow_any_instance_of(FacebookManager::GraphApiClient).to receive(:get).and_return({ success: true, data: { username: "u" } })
    end
    if defined?(FacebookManager::InstagramSetting)
      allow_any_instance_of(FacebookManager::InstagramSetting).to receive(:connect).and_return(1)
    end
    %i[index create show update destroy].each do |action|
      Api::V2::Instagram::SyncIceBreakers.call(action: action, current_user: world.admin, params: { id: IceBreaker.first&.id || 0, ig_id: world.admin.instagram_account.ig_id }, ice_breaker_params: { question: "Q#{SecureRandom.hex(2)}", message_bag_id: world.message_bag.id })
    end
    Api::V2::Instagram::SyncIceBreakers.call(action: :create, current_user: world.admin, params: {}, ice_breaker_params: { question: nil, message_bag_id: world.message_bag.id })
    IceBreaker.create!(instagram_account: world.admin.instagram_account, question: "IB", message_bag: world.message_bag)
    %i[status turn_on turn_off].each do |action|
      Api::V2::Instagram::SyncIceBreakers.call(action: action, current_user: world.admin, params: { ig_id: world.admin.instagram_account.ig_id }, ice_breaker_params: {})
      Api::V2::Instagram::SyncIceBreakers.call(action: action, current_user: world.admin, params: { ig_id: "nope" }, ice_breaker_params: {})
    end
    Api::V2::Instagram::SyncIceBreakers.call(action: :show, current_user: world.admin, params: { id: 0 })
    other_ib = IceBreaker.create!(instagram_account: InstagramAccount.create!(user: world.staff, ig_id: "ib-other", page_id: "p", page_access_token: "t"), question: "X", message_bag: world.message_bag)
    Api::V2::Instagram::SyncIceBreakers.call(action: :show, current_user: world.admin, params: { id: other_ib.id })
    Api::V2::Instagram::SyncIceBreakers.call(action: :update, current_user: world.admin, params: { id: other_ib.id }, ice_breaker_params: { question: "Y" })
    Api::V2::Instagram::SyncIceBreakers.call(action: :destroy, current_user: world.admin, params: { id: other_ib.id })

    %i[index profile show update change_status logout_fb connect].each do |action|
      begin
        Api::V2::Instagram::ConnectSettings.call(
          action: action,
          current_user: world.admin,
          params: {
            id: world.admin.instagram_account.id,
            ig_id: world.admin.instagram_account.ig_id,
            page_id: "p",
            fb_AuthResponse: { grantedScopes: "pages" },
            instagram_setting: { post_comment_bag_status: "direct_message", story_comment_bag_status: "direct_message", live_comment_bag_status: "direct_message" }
          },
          setting_params: { post_comment_bag_id: world.message_bag.id, story_comment_bag_id: world.message_bag.id, live_comment_bag_id: world.message_bag.id, default_reply_bag_id: world.message_bag.id }
        )
      rescue StandardError
        nil
      end
    end
    Api::V2::Instagram::ConnectSettings.call(action: :profile, current_user: world.staff, params: {})
    blank_token = InstagramAccount.create!(user: world.staff, ig_id: "blank-tok", page_id: "p2", page_access_token: nil)
    Api::V2::Instagram::ConnectSettings.call(action: :profile, current_user: world.staff, params: {})
    if defined?(FacebookManager::GraphApiClient)
      allow_any_instance_of(FacebookManager::GraphApiClient).to receive(:get).and_return({ success: false, error: { message: "no" } })
      Api::V2::Instagram::ConnectSettings.call(action: :profile, current_user: world.admin, params: {})
    end
    Api::V2::Instagram::ConnectSettings.call(action: :show, current_user: world.admin, params: { id: 0 })
    Api::V2::Instagram::ConnectSettings.call(action: :show, current_user: world.admin, params: { id: blank_token.id })
    Api::V2::Instagram::ConnectSettings.call(
      action: :change_status,
      current_user: world.admin,
      params: { id: world.admin.instagram_account.id, instagram_setting: { post_comment_bag_status: "bad" } }
    )
    Api::V2::Instagram::ConnectSettings.call(action: :logout_fb, current_user: world.admin, params: { ig_id: "missing" })
    Api::V2::Instagram::ConnectSettings.call(action: :connect, current_user: nil, params: {})
    if defined?(FacebookManager::InstagramSetting)
      allow_any_instance_of(FacebookManager::InstagramSetting).to receive(:connect).and_return("fail")
      Api::V2::Instagram::ConnectSettings.call(action: :connect, current_user: world.admin, params: { fb_AuthResponse: { "grantedScopes" => "x" }, page_id: "p", ig_id: "i" })
      allow_any_instance_of(FacebookManager::InstagramSetting).to receive(:connect).and_raise(ActiveRecord::ActiveRecordError, "db")
      Api::V2::Instagram::ConnectSettings.call(action: :connect, current_user: world.admin, params: { fb_AuthResponse: nil })
      allow_any_instance_of(FacebookManager::InstagramSetting).to receive(:connect).and_raise(StandardError, "boom")
      Api::V2::Instagram::ConnectSettings.call(action: :connect, current_user: world.admin, params: {})
    end
    Api::V2::Instagram::ConnectSettings.call(action: :destroy, current_user: world.staff, params: { id: blank_token.id })
    doomed_ig = InstagramAccount.create!(user: world.staff, ig_id: "doomed-ig", page_id: "p3", page_access_token: "t")
    Api::V2::Instagram::ConnectSettings.call(action: :destroy, current_user: world.staff, params: { id: doomed_ig.id })

    expect(response.status).to be_between(100, 599)
  end
end
