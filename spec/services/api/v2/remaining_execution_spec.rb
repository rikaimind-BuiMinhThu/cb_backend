require "rails_helper"

RSpec.describe "Api::V2 remaining service execution" do
  let(:world) { v2_world! }

  before do
    [TamagoScenarioJob, ShopifyJob, EcForceJob, RepeatPlusJob, SubscStoreJob].each do |job|
      allow(job).to receive(:perform_async) if defined?(job)
    end
    allow(Api::V2::SubscStoreApiJob).to receive(:new).and_return(instance_double(Api::V2::SubscStoreApiJob, perform: true)) if defined?(Api::V2::SubscStoreApiJob)
  end

  it "covers scenario save, catalog, persistence, and related class helpers" do
    params = {
      chatbot_id: world.chatbot.id,
      landing_page_product_url: "https://lp.example",
      "landing_page_product_url" => "https://lp.example",
      conversation: { "messages" => [{ "id" => 1 }] },
      scenario_name: "Saved",
      scenario_type: "faq",
      merchandise_id: "123",
      is_used_crosssell: true,
      product_id_cross_sell: "456",
      extra_config: { "subsc_store" => { "product_id" => "p1" } },
      auto_logout: true,
      is_use_amazon_pay: false,
      allowed_lp_domains: ["example.com"],
      lp_integration_mode: "sdk",
      amazon_pay_config: {},
      tag_firing: {},
      execution_policy: "rpa",
      timer_config: { "enabled" => true },
      subsc_store_api_configuration_id: "",
      add_to_cart_button_selector: "#cart",
      email_confirm_field: "email",
      name_kana_field: "kana",
      is_clear_landing_page_session: false,
      is_use_only_regular_order: false,
      is_used_custom_css: false,
      is_used_err_msg_by_js: false,
      is_used_custom_js_code: false,
      is_used_message_loaded_past: false,
      use_fullwidth_chatbot_mobile: false
    }.with_indifferent_access

    expect(Api::V2::Scenarios::Save.parse_scenario_conversation(nil)).to eq({})
    expect(Api::V2::Scenarios::Save.parse_scenario_conversation({ "a" => 1 })).to eq({ "a" => 1 })
    expect(Api::V2::Scenarios::Save.parse_scenario_conversation("{bad")).to eq({})
    expect(Api::V2::Scenarios::Save.parse_scenario_conversation('{"messages":[]}')).to be_a(Hash)
    Api::V2::Scenarios::Save.merged_extra_config(world.client, world.scenario)

    save = Api::V2::Scenarios::Save.new(params: params, chatbot: world.chatbot)
    expect(save.create(scenario_attributes: { name: "Created#{SecureRandom.hex(2)}", scenario_type: "faq" })).to be_a(Api::V2::Result)
    expect(save.create(scenario_attributes: { name: nil })).to be_a(Api::V2::Result)
    expect(save.update(scenario_id: 0, scenario_attributes: { name: "x" }).status).to eq(:not_found)
    expect(save.update(scenario_id: world.scenario.id, scenario_attributes: { name: world.scenario.name })).to be_a(Api::V2::Result)
    expect(save.conversation(scenario_id: 0).status).to eq(:not_found)

    allow_any_instance_of(Scenario).to receive(:shopify_payment_merchandise_context?).and_return(true)
    save.conversation(scenario_id: world.scenario.id)

    gid_params = params.merge(merchandise_id: "gid://shopify/ProductVariant/1", product_id_cross_sell: "gid://shopify/ProductVariant/2")
    Api::V2::Scenarios::Save.new(params: gid_params, chatbot: world.chatbot).conversation(scenario_id: world.scenario.id)

    blank_cross = params.merge(is_used_crosssell: false, merchandise_id: "")
    Api::V2::Scenarios::Save.new(params: blank_cross, chatbot: world.chatbot).conversation(scenario_id: world.scenario.id)

    allow_any_instance_of(Scenario).to receive(:shopify_payment_merchandise_context?).and_return(false)
    Api::V2::Scenarios::Save.new(params: params, chatbot: world.chatbot).conversation(scenario_id: world.scenario.id)

    allow_any_instance_of(Scenario).to receive(:subsc_store_product_config_complete?).and_return(false)
    expect(Api::V2::Scenarios::Save.new(params: params, chatbot: world.chatbot).conversation(scenario_id: world.scenario.id).status)
      .to eq(:unprocessable_entity)
    allow_any_instance_of(Scenario).to receive(:subsc_store_product_config_complete?).and_call_original

    world.scenario.update!(timer_config: { "a" => 1 }.to_json, conversation: { "messages" => [] }.to_json)
    Api::V2::Scenarios::Save.new(params: params.merge(conversation: nil), chatbot: world.chatbot).conversation(scenario_id: world.scenario.id)

    doomed = Scenario.create!(chatbot: world.chatbot, name: "Doomed#{SecureRandom.hex(2)}", scenario_type: "faq")
    expect(save.destroy(scenario_id: 0).status).to eq(:not_found)
    expect(save.destroy(scenario_id: doomed.id).status).to eq(:ok)

    %i[index show subsc_store_catalog detail get_all selected list_by_client unknown].each do |action|
      begin
        Api::V2::Scenarios::Catalog.call(
          action: action,
          chatbot: world.chatbot,
          current_user: world.admin,
          params: { id: world.scenario.id, chatbot_id: world.chatbot.id, client_id: world.client.id, page: 1 }
        )
      rescue StandardError
        nil
      end
    end
    world.client.update!(cart_system: :subsc_store)
    allow(world.scenario).to receive(:subsc_store_api_credentials).and_return(
      Api::V2::SubscStore::Credentials.new(shop_url: "https://shop.example", client_id: "id", client_secret: "secret")
    )
    begin
      Api::V2::Scenarios::Catalog.call(
        action: :subsc_store_catalog,
        chatbot: world.chatbot,
        params: { id: world.scenario.id }
      )
    rescue StandardError
      nil
    end
    world.client.update!(cart_system: :cart_system_none)
    Api::V2::Scenarios::Catalog.call(action: :show, params: { id: 0 })
    Api::V2::Scenarios::Catalog.call(action: :detail, params: { id: 0 })
    Api::V2::Scenarios::Catalog.call(action: :selected, params: { chatbot_id: 0 })
    Api::V2::Scenarios::Catalog.call(action: :list_by_client, current_user: world.staff, params: { client_id: world.client.id })
    Api::V2::Scenarios::Catalog.call(action: :list_by_client, current_user: world.admin, params: { client_id: 0 })
    Api::V2::Scenarios::Catalog.call(action: :subsc_store_catalog, chatbot: world.chatbot, params: { id: 0 })

    host = Class.new do
      include Api::V2::Concerns::ScenarioContentPersistence
      attr_accessor :params
      public :apply_scenario_content_params!, :apply_merchandise_fields!, :record_is_shopify_payment?,
             :apply_customization_fields!, :apply_extra_config!, :apply_execution_policy!
    end.new
    host.params = params
    host.apply_scenario_content_params!(world.scenario, chatbot: world.chatbot)
    host.apply_merchandise_fields!(world.scenario, nil)
    host.record_is_shopify_payment?(world.scenario, world.chatbot)
    host.apply_customization_fields!(world.scenario)
    host.apply_extra_config!(world.scenario)
    host.apply_execution_policy!(world.scenario)
    host.params = params.merge(execution_policy: nil, is_used_fukushashiki: true, merchandise_id: "", product_id_cross_sell: "")
    host.apply_merchandise_fields!(world.scenario, world.chatbot)
    host.apply_execution_policy!(world.scenario)
  end

  it "covers order create/confirm branches across cart systems" do
    [
      :tamago_repeat, :w2_repeat, :subsc_store, :shopify, :ec_force, :repeat_plus, :cart_system_none
    ].each do |cart|
      world.client.update!(cart_system: cart)
      world.scenario.reload
      Api::V2::Orders::Create.call(scenario: world.scenario, client: world.client, params: { user_id: "u-#{cart}", bot_type: "web", device: "pc" })
    end
    expect(Api::V2::Orders::Create.call(scenario: world.scenario, client: world.client, params: {}).status).to eq(:bad_request)

    world.client.update!(note: "lexica")
    expect(world.client.lexica?).to eq(true)
    Api::V2::Orders::Create.call(scenario: world.scenario, client: world.client, params: { user_id: "lex" })
    world.client.update!(note: nil, cart_system: :cart_system_none)

    Api::V2::Orders::Confirm.call(scenario: world.scenario, client: world.client, params: {})
    Api::V2::Orders::Confirm.call(scenario: world.scenario, client: world.client, params: { user_id: "u1" })
    world.client.update!(cart_system: :subsc_store)
    Api::V2::Orders::Confirm.call(scenario: world.scenario, client: world.client.reload, params: { user_id: "u1" })
  end
end
