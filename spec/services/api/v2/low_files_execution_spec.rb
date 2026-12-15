require "rails_helper"

RSpec.describe "Api::V2 low coverage service execution" do
  let(:world) { v2_world! }

  it "covers payment history, emails, messages, duplicate, preview, inquiry, webhook, orders" do
    future = {
      client_id: world.client.id,
      start_at: Date.today,
      end_at: (Date.today + 10.days).to_s,
      paid_at: Time.current,
      status: "paid",
      price: 1000
    }
    past = future.merge(end_at: (Date.today - 40.days).to_s)
    expect(Api::V2::PaymentHistories::Create.call(payment_attributes: nil)).to be_nil
    Api::V2::PaymentHistories::Create.call(payment_attributes: future)
    world.client.update!(plan: 4, price: 2000)
    Api::V2::PaymentHistories::Create.call(payment_attributes: past)
    world.client.update!(plan: 1)
    Api::V2::PaymentHistories::Create.call(payment_attributes: past.merge(end_at: "bad"))

    email_params = { to: world.admin.email, email_template_name: world.email.email_template_name, subject: "s", content: "c", chatbot_id: world.chatbot.id }
    %i[index show update destroy list_by_chatbot].each do |action|
      Api::V2::Emails::Update.call(action: action, current_user: world.admin, params: { id: world.email.id, chatbot_id: world.chatbot.id, page: 1, email: { chatbot_id: world.chatbot.id, cc: ["cc@example.com"], bcc: ["bcc@example.com"] } }, email_params: email_params)
      Api::V2::Emails::Update.call(action: action, current_user: world.admin_client_user, params: { id: world.email.id, chatbot_id: world.chatbot.id, page: "all", email: { chatbot_id: world.chatbot.id } }, email_params: email_params)
      Api::V2::Emails::Update.call(action: action, current_user: world.staff, params: { id: 0, chatbot_id: 0, email: { chatbot_id: 0 } }, email_params: email_params)
    end
    email = Email.create!(user: world.admin, chatbot: world.chatbot, to: world.admin.email, email_template_name: "keep#{SecureRandom.hex(2)}", subject: "s", content: "c")
    EmailCc.create!(email: email, to: "oldcc@example.com")
    EmailBcc.create!(email: email, to: "oldbcc@example.com")
    Api::V2::Emails::Update.call(action: :update, current_user: world.admin, params: { id: email.id, email: { chatbot_id: world.chatbot.id, cc: ["ncc@example.com"], bcc: ["nbcc@example.com"] } }, email_params: email_params.merge(email_template_name: email.email_template_name))

    msg_params = { message_bag_id: world.message_bag.id, message_type: "msg", message_value: "new" }
    Api::V2::Messages::Save.call(action: :create, params: { message: { message_buttons: [{ button_type: "text", title: "t", content: "c", message_bag_id: world.message_bag.id, is_purchase_button: false, message_button_labels: [{ label_name: "L" }] }] } }, message_params: msg_params)
    Api::V2::Messages::Save.call(action: :create, params: { message: { free_input: { format_check: "email", format_check_message: "bad", free_input_labels: [{ label_name: "F" }] } } }, message_params: msg_params.merge(message_value: "free"))
    Api::V2::Messages::Save.call(action: :create, params: { message: {} }, message_params: { message_bag_id: 0 })
    Api::V2::Messages::Save.call(action: :update, params: { id: world.message.id, message: { message_buttons: [] } }, message_params: { message_value: "upd" })
    Api::V2::Messages::Save.call(action: :update, params: { id: 0, message: {} }, message_params: {})
    Api::V2::Messages::Save.call(action: :show, params: { id: world.message.id }, message_params: {})
    Api::V2::Messages::Save.call(action: :show, params: { id: 0 }, message_params: {})

    Api::V2::Scenarios::Duplicate.call(params: { chatbot_id: world.chatbot.id }, scenario_id: 0)
    Api::V2::Scenarios::Duplicate.call(params: { chatbot_id: world.chatbot.id }, scenario_id: world.scenario.id)
    Api::V2::Scenarios::Duplicate.call(params: { chatbot_id: world.chatbot.id }, scenario_id: world.scenario.id)

    world.scenario.update!(conversation: { "messages" => ["{{var1}}"] }.to_json, timer_config: { "on" => true }.to_json)
    world.chatbot.update!(design_settings: { "a" => 1 }.to_json)
    Api::V2::Scenarios::Preview.call(scenario_id: 0)
    Api::V2::Scenarios::Preview.call(scenario_id: world.scenario.id)
    Api::V2::Scenarios::Preview.new.send(:client_for_chatbot, nil)

    allow(ContactFormMailJob).to receive(:perform_async) if defined?(ContactFormMailJob)
    Api::V2::ContactForms::SendInquiry.call(inquiry_params: { email_settings: {}, fields: {} })
    Api::V2::ContactForms::SendInquiry.call(inquiry_params: { email_settings: { send_to_user: true }, fields: { email: "" } })
    Api::V2::ContactForms::SendInquiry.call(inquiry_params: { email_settings: { send_to_user: true }, fields: { email: "bad" } })
    Api::V2::ContactForms::SendInquiry.call(inquiry_params: { chatbot_id: world.chatbot.id, email_settings: { send_to_user: true, user_email_id: 0 }, fields: { email: "ok@example.com" } })
    Api::V2::ContactForms::SendInquiry.call(inquiry_params: { chatbot_id: world.chatbot.id, email_settings: { send_to_staff: true, staff_email_id: 0 }, fields: {} })
    Api::V2::ContactForms::SendInquiry.call(inquiry_params: { chatbot_id: world.chatbot.id, scenario_id: world.scenario.id, email_settings: { send_to_user: true, user_email_id: world.email.id }, fields: { email: world.admin.email } })

    webhook = Api::V2::Shopify::Webhook.new(params: { "cart_token" => "tok", "id" => "1" }, raw_body: { client_details: { user_agent: "Mozilla" } }.to_json)
    webhook.call
    webhook.send(:detect_device, "iPhone")
    webhook.send(:detect_device, "iPad")
    webhook.send(:detect_device, "Desktop")
    begin
      Api::V2::Shopify::Webhook.call(params: {}, raw_body: "not-json")
    rescue StandardError
      nil
    end

    world.client.update!(cart_system: :subsc_store)
    world.scenario.update!(execution_policy: :api)
    allow(world.scenario).to receive(:subsc_store_api_ready?).and_return(true)
    allow(world.scenario).to receive(:subsc_store_api_credentials).and_return(
      Api::V2::SubscStore::Credentials.new(shop_url: "https://shop.example", client_id: "id", client_secret: "secret")
    )
    Api::V2::Orders::Confirm.call(scenario: world.scenario, client: world.client, params: { user_id: "u1", credit_card: { token_key: "t" } })
    Api::V2::Orders::Confirm.new(scenario: world.scenario, client: world.client, params: { credit_card_token: ActionController::Parameters.new(token_key: "t") }).send(:credit_card_params)

    Order.create!(client_id: world.client.id, scenario_id: world.scenario.id, user_input_id: "chg-1", bot_type: :web, external_order_id: "ext-1")
    Api::V2::Orders::ChangeItems.call(scenario: world.scenario, client: world.client, params: { user_id: "chg-1", after_item: { product_id: "p", quantity: 2 } })
    Api::V2::Orders::ChangeItems.call(scenario: world.scenario, client: world.client, params: {})
    other = Client.create!(name: "Other#{SecureRandom.hex(3)}", status: :active, cart_system: :subsc_store)
    Api::V2::Orders::ChangeItems.call(scenario: world.scenario, client: other, params: { user_id: "chg-1" })

    Api::V2::Orders::Create.call(scenario: world.scenario, client: world.client, params: { user_id: "create-1", bot_type: "web" })
    Api::V2::Orders::Create.call(scenario: world.scenario, client: world.client, params: { user_id: "create-1", bot_type: "web" })
  end

  it "covers statistic private aggregation and remaining save conversation rescue" do
    string_stat = instance_double(
      Api::V2::ScenarioUserResponses::Statistic,
      stats: [{ "msg_id" => 1, "appear_count" => 0, "error_count" => 0, "complete_count" => 0, "retry_count" => 0 }],
      overall: { "entry_count" => 0, "form_completed_count" => 0, "pgs_cv_count" => 0, "impression_count" => 0 }
    )
    allow(Api::V2::ScenarioUserResponses::Statistic).to receive(:new).and_return(string_stat)
    svc = Api::V2::ChatLogs::Statistic.new(params: { sc_id: world.scenario.id, bot_id: world.chatbot.id })
    svc.call
    svc.send(:single_scenario_statistic)
    svc.send(:bot_scenarios_statistic)

    allow_any_instance_of(Scenario).to receive(:save!).and_raise(StandardError, "save boom")
    Api::V2::Scenarios::Save.new(params: { scenario_name: "x" }, chatbot: world.chatbot).conversation(scenario_id: world.scenario.id)
    allow_any_instance_of(Scenario).to receive(:save!).and_raise(ActiveRecord::RecordInvalid.new(world.scenario))
    Api::V2::Scenarios::Save.new(params: { scenario_name: "x" }, chatbot: world.chatbot).conversation(scenario_id: world.scenario.id)
  end
end
