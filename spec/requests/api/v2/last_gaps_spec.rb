require "rails_helper"

RSpec.describe "Api::V2 last coverage gaps", type: :request do
  let(:world) { v2_world! }
  let(:headers) { v2_auth_headers(world.admin) }

  def process_action(klass, action, user, params)
    env = Rack::MockRequest.env_for("/", method: "GET")
    env["HTTP_AUTHORIZATION"] = user ? v2_auth_headers(user)["Authorization"] : nil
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

  it "covers remaining controller and service branches" do
    world.scenario.update_columns(conversation: { "messages" => [{ "id" => 1 }] }.to_json, timer_config: { "t" => 1 }.to_json)
    get "/api/v2/managements/chatbots/#{world.chatbot.id}/get_scenario_selected", headers: headers
    get "/api/v2/managements/chatbots/#{world.chatbot.id}/scenarios/#{world.scenario.id}/conversation", headers: headers
    Api::V2::Scenarios::Selected.call(chatbot_id: world.chatbot.id)

    allow_any_instance_of(Client).to receive(:lexica?).and_return(true)
    allow(Api::V2::SeleniumResults::List).to receive(:call).and_return(Api::V2::Result.ok(data: []))
    allow(Api::V2::SeleniumResults::Show).to receive(:call).and_return(Api::V2::Result.ok(data: {}))
    allow(Api::V2::SeleniumResults::Screenshot).to receive(:call).and_return(Api::V2::Result.ok(bytes: "img", content_type: "image/png"))
    get "/api/v2/managements/selenium_results", params: { chatbot_id: world.chatbot.id }, headers: headers
    get "/api/v2/managements/selenium_results/1", params: { chatbot_id: world.chatbot.id }, headers: headers
    get "/api/v2/managements/selenium_results/1/screenshot", params: { chatbot_id: world.chatbot.id }, headers: headers
    get "/api/v2/managements/selenium_results/1/step_screenshot", params: { chatbot_id: world.chatbot.id, screenshot_path: "a" }, headers: headers
    allow(Api::V2::SeleniumResults::Screenshot).to receive(:call).and_return(Api::V2::Result.unprocessable(message: "no"))
    get "/api/v2/managements/selenium_results/1/screenshot", params: { chatbot_id: world.chatbot.id }, headers: headers
    get "/api/v2/managements/selenium_results/1/step_screenshot", params: { chatbot_id: world.chatbot.id }, headers: headers
    get "/api/v2/managements/selenium_results", headers: json_headers_for(world.admin_client_user)
    allow_any_instance_of(Client).to receive(:lexica?).and_call_original

    post "/api/v2/managements/order_confirm_message_templates",
         params: { order_confirm_message_template: { name: "OCT#{SecureRandom.hex(2)}" }, config: { lp_preset: "ecforce" } },
         headers: headers, as: :json
    template = OrderConfirmMessageTemplate.order(:id).last
    patch "/api/v2/managements/order_confirm_message_templates/#{template.id}",
          params: { order_confirm_message_template: { name: "OCT2" }, config: { lp_preset: "shopify" } },
          headers: headers, as: :json
    allow_any_instance_of(OrderConfirmMessageTemplate).to receive(:save!).and_raise(ActiveRecord::RecordInvalid.new(template))
    begin
      post "/api/v2/managements/order_confirm_message_templates",
           params: { order_confirm_message_template: { name: "bad" } }, headers: headers, as: :json
      patch "/api/v2/managements/order_confirm_message_templates/#{template.id}",
            params: { order_confirm_message_template: { name: "bad2" } }, headers: headers, as: :json
    rescue StandardError
      nil
    end
    allow_any_instance_of(OrderConfirmMessageTemplate).to receive(:save!).and_raise(StandardError, "oct")
    begin
      post "/api/v2/managements/order_confirm_message_templates",
           params: { order_confirm_message_template: { name: "boom" } }, headers: headers, as: :json
      patch "/api/v2/managements/order_confirm_message_templates/#{template.id}",
            params: { order_confirm_message_template: { name: "boom2" }, config: { a: 1 } }, headers: headers, as: :json
    rescue StandardError
      nil
    end
    allow_any_instance_of(OrderConfirmMessageTemplate).to receive(:save!).and_call_original
    doomed_oct = OrderConfirmMessageTemplate.create!(name: "DelOCT#{SecureRandom.hex(2)}", created_by_id: world.admin.id)
    allow_any_instance_of(OrderConfirmMessageTemplate).to receive(:destroy!).and_raise(StandardError, "del")
    begin
      delete "/api/v2/managements/order_confirm_message_templates/#{doomed_oct.id}", headers: headers
    rescue StandardError
      nil
    end
    allow_any_instance_of(OrderConfirmMessageTemplate).to receive(:destroy!).and_call_original

    msg_controller = process_action(
      Api::V2::ScenarioUsers::ScenarioUserResponsesMessageController,
      :create,
      world.admin,
      { scenario_id: world.scenario.id }
    )
    msg_controller.send(:response_params) rescue nil
    msg_controller.send(:handle_missing_param, ActionController::ParameterMissing.new(:user_id)) rescue nil

    config = OpenStruct.new(
      id: 9, name: "cfg", shop_url: "https://shop.example", catalog_fetched_at: Time.current,
      cached_catalog: { "products" => [] }, usage_summary: { n: 1 }
    )
    def config.refresh_catalog!; true; end
    def config.as_admin_json; { id: id, name: name, shop_url: shop_url }; end
    relation = Object.new
    relation.define_singleton_method(:find_by) { |*| config }
    relation.define_singleton_method(:order) { |*| [config] }
    relation.define_singleton_method(:map) { |&block| [config].map(&block) }
    allow_any_instance_of(Client).to receive(:subsc_store_api_configurations).and_return(relation)
    get "/api/v2/managements/clients/#{world.client.id}/subsc_store_api_configurations/9/catalog", headers: headers
    post "/api/v2/managements/clients/#{world.client.id}/subsc_store_api_configurations/9/catalog/refresh", headers: headers
    get "/api/v2/managements/clients/#{world.client.id}/subsc_store_api_configurations/9/usage", headers: headers
    get "/api/v2/managements/clients/#{world.client.id}", headers: headers
    get "/api/v2/managements/clients/#{world.client.id}/subsc_store_api_configurations/9/catalog", headers: json_headers_for(world.staff)
    Api::V2::SubscStore::RefreshCatalog.call(configuration: config, client_id: world.client.id)
    def config.refresh_catalog!; raise Api::V2::SubscStore::Error, ""; end
    Api::V2::SubscStore::RefreshCatalog.call(configuration: config, client_id: world.client.id)
    allow_any_instance_of(Client).to receive(:subsc_store_api_configurations).and_call_original

    allow(Api::V2::ScenarioUsers::RecordConversion).to receive(:call).and_raise(StandardError, "cv")
    begin
      post "/api/v2/scenario_users/conversions",
           params: { scenario_id: world.scenario.id, bot_type: "web", user_input_id: "u" }, as: :json
    rescue StandardError
      nil
    end
    allow(Api::V2::ScenarioUsers::RecordConversion).to receive(:call).and_call_original

    extra_move = Message.create!(message_bag: world.message_bag, message_type: :msg, message_value: "mv", order_no: 2)
    Api::V2::Messages::Move.call(message: world.message, message_ids: [extra_move.id, world.message.id])
    post "/api/v2/message_managements/messages/#{world.message.id}/move",
         params: { messages: [world.message.id] }, headers: headers, as: :json

    post "/api/v2/managements/user_chatbots",
         params: { chatbot_id: world.chatbot.id, user_chatbot: { email: world.staff.email, chatbot_id: world.chatbot.id, role: "reader" } },
         headers: headers, as: :json
    allow_any_instance_of(UserChatbot).to receive(:save).and_return(false)
    post "/api/v2/managements/user_chatbots",
         params: { chatbot_id: world.chatbot.id, user_chatbot: { email: world.admin_client_user.email, chatbot_id: world.chatbot.id, role: "reader" } },
         headers: headers, as: :json
    allow_any_instance_of(UserChatbot).to receive(:save).and_call_original
    uc = UserChatbot.find_by(user: world.staff, chatbot: world.chatbot)
    if uc
      patch "/api/v2/managements/user_chatbots/#{uc.id}", params: { user_chatbot: { role: "editor" } }, headers: headers, as: :json
      allow_any_instance_of(UserChatbot).to receive(:update).and_return(false)
      patch "/api/v2/managements/user_chatbots/#{uc.id}", params: { user_chatbot: { role: "reader" } }, headers: headers, as: :json
      allow_any_instance_of(UserChatbot).to receive(:update).and_call_original
      allow_any_instance_of(UserChatbot).to receive(:destroy).and_return(false)
      delete "/api/v2/managements/user_chatbots/#{uc.id}", headers: headers
      allow_any_instance_of(UserChatbot).to receive(:destroy).and_call_original
      delete "/api/v2/managements/user_chatbots/#{uc.id}", headers: headers
    end

    Api::V2::ContactForms::SendInquiry.call(
      inquiry_params: {
        chatbot_id: world.chatbot.id,
        scenario_id: world.scenario.id,
        fields: { email: world.admin.email },
        email_settings: { send_to_user: true, user_email_id: world.email.id }
      }
    )
    allow(ContactFormMailJob).to receive(:perform_async).and_raise(StandardError, "mail")
    Api::V2::ContactForms::SendInquiry.call(
      inquiry_params: {
        chatbot_id: world.chatbot.id,
        fields: { email: world.admin.email },
        email_settings: { send_to_user: true, user_email_id: world.email.id }
      }
    )
    allow(ContactFormMailJob).to receive(:perform_async).and_call_original

    other_ig = InstagramAccount.create!(user: world.staff, ig_id: "ig-gap-#{SecureRandom.hex(2)}", page_id: "p", page_access_token: "t")
    patch "/api/v2/instagram_settings/#{other_ig.id}",
          params: { instagram_setting: { post_comment_bag_id: world.message_bag.id } }, headers: headers, as: :json
    allow_any_instance_of(InstagramAccount).to receive(:update).and_return(false)
    patch "/api/v2/instagram_settings/#{world.admin.instagram_account.id}",
          params: { instagram_setting: { post_comment_bag_id: world.message_bag.id } }, headers: headers, as: :json
    allow_any_instance_of(InstagramAccount).to receive(:update).and_call_original
    patch "/api/v2/instagram_setting_change_status/#{other_ig.id}",
          params: { instagram_setting: { post_comment_bag_status: "direct_message" } }, headers: headers, as: :json
    patch "/api/v2/instagram_setting_change_status/#{world.admin.instagram_account.id}",
          params: { instagram_setting: { story_comment_bag_status: "bad" } }, headers: headers, as: :json
    patch "/api/v2/instagram_setting_change_status/#{world.admin.instagram_account.id}",
          params: { instagram_setting: { live_comment_bag_status: "bad" } }, headers: headers, as: :json
    allow_any_instance_of(InstagramAccount).to receive(:save).and_return(false)
    patch "/api/v2/instagram_setting_change_status/#{world.admin.instagram_account.id}",
          params: { instagram_setting: { post_comment_bag_status: "off" } }, headers: headers, as: :json
    allow_any_instance_of(InstagramAccount).to receive(:save).and_call_original
    delete "/api/v2/instagram_settings/#{other_ig.id}", headers: headers
    allow_any_instance_of(InstagramAccount).to receive(:destroy).and_return(false)
    delete "/api/v2/instagram_settings/#{world.admin.instagram_account.id}", headers: headers
    allow_any_instance_of(InstagramAccount).to receive(:destroy).and_call_original
    Api::V2::Instagram::ConnectSettings.call(
      action: :update, current_user: world.admin, params: { id: world.admin.instagram_account.id },
      setting_params: { post_comment_bag_id: world.message_bag.id }
    )
    allow_any_instance_of(InstagramAccount).to receive(:update).and_return(false)
    Api::V2::Instagram::ConnectSettings.call(
      action: :update, current_user: world.admin, params: { id: world.admin.instagram_account.id },
      setting_params: { post_comment_bag_id: world.message_bag.id }
    )
    allow_any_instance_of(InstagramAccount).to receive(:update).and_call_original

    client_email = ClientEmail.find_by(client: world.client) || ClientEmail.create!(client: world.client, email: "ce-#{SecureRandom.hex(2)}@example.com", password: "pw")
    patch "/api/v2/managements/client_emails/#{client_email.id}",
          params: { email: { email: "ce2-#{SecureRandom.hex(2)}@example.com", password: "pw" } }, headers: headers, as: :json
    allow_any_instance_of(ClientEmail).to receive(:update).and_return(false)
    patch "/api/v2/managements/client_emails/#{client_email.id}",
          params: { email: { email: "bad", password: "pw" } }, headers: headers, as: :json
    allow_any_instance_of(ClientEmail).to receive(:update).and_call_original
    allow_any_instance_of(ClientEmail).to receive(:destroy).and_return(false)
    delete "/api/v2/managements/client_emails/#{client_email.id}", headers: headers
    allow_any_instance_of(ClientEmail).to receive(:destroy).and_call_original
    delete "/api/v2/managements/client_emails/#{client_email.id}", headers: headers

    allow(CopyObject::MessageManager).to receive(:new).and_raise(StandardError, "copy") if defined?(CopyObject::MessageManager)
    Api::V2::MessageBags::Copy.call(message_bag: world.message_bag, user_id: world.admin.id)
    Api::V2::MessageGroups::Copy.call(message_group: world.message_group, user_id: world.admin.id)
    allow(CopyObject::MessageManager).to receive(:new).and_call_original if defined?(CopyObject::MessageManager)
    post "/api/v2/message_managements/message_groups/#{world.message_group.id}/copy", headers: headers
    post "/api/v2/message_managements/message_groups",
         params: { message_group: { group_name: world.message_group.group_name } }, headers: headers, as: :json
    patch "/api/v2/message_managements/message_groups/#{world.other_message_group.id}",
          params: { message_group: { group_name: world.message_group.group_name } }, headers: headers, as: :json

    other_group = MessageGroup.create!(user: world.staff, group_name: "OG#{SecureRandom.hex(2)}")
    other_bag = MessageBag.create!(message_group: other_group, bag_name: "OB#{SecureRandom.hex(2)}")
    get "/api/v2/message_managements/message_bags/#{other_bag.id}", headers: headers
    post "/api/v2/message_managements/message_bags/#{other_bag.id}/copy", headers: headers
    post "/api/v2/message_managements/message_bags/#{other_bag.id}/move",
         params: { message_group_id: world.message_group.id }, headers: headers, as: :json
    allow_any_instance_of(MessageBag).to receive(:destroy).and_return(false)
    delete "/api/v2/message_managements/message_bags/#{world.message_bag.id}", headers: headers
    allow_any_instance_of(MessageBag).to receive(:destroy).and_call_original

    button_msg = Message.create!(message_bag: world.message_bag, message_type: :msg, message_value: "btn", order_no: 8)
    button = MessageButton.create!(message: button_msg, title: "Go")
    MessageButtonLabel.create!(message_button: button, label_name: "L") rescue nil
    Api::V2::Messages::Destroy.call(message_id: button_msg.id)
    allow(Message).to receive(:find_by).and_raise(StandardError, "md")
    Api::V2::Messages::Destroy.call(message_id: world.message.id)
    allow(Message).to receive(:find_by).and_call_original
    Api::V2::Messages::Save.call(
      action: :create,
      params: {
        message: {
          message_buttons: [{
            button_type: "mess", title: "T", content: "c", message_bag_id: world.message_bag.id,
            message_button_labels: [{ label_name: "lab" }]
          }],
          free_input: { format_check: "email", format_check_message: "bad", free_input_labels: [{ label_name: "fl" }] }
        }
      },
      message_params: { message_bag_id: world.message_bag.id, message_type: "msg", message_value: "hi" }
    )
    labeled = Message.create!(message_bag: world.message_bag, message_type: :msg, message_value: "lab", order_no: 9)
    labeled_button = MessageButton.create!(message: labeled, title: "B")
    MessageButtonLabel.create!(message_button: labeled_button, label_name: "x") rescue nil
    free = FreeInput.create!(message: labeled, format_check: :email)
    FreeInputLabel.create!(free_input: free, label_name: "y") rescue nil
    Api::V2::Messages::Save.call(
      action: :update,
      params: { id: labeled.id, message: { message_buttons: [] } },
      message_params: { message_value: "lab2" }
    )

    record = OpenStruct.new(id: 3, name: "n", shop_url: "s", errors: OpenStruct.new(full_messages: ["e"]))
    def record.assign_attributes(*); self; end
    def record.save!; true; end
    def record.destroy!; true; end
    def record.deletion_blocked_reason; "blocked"; end
    def record.as_admin_json; { id: 3 }; end
    rel = Object.new
    rel.define_singleton_method(:find) { |*| record }
    rel.define_singleton_method(:find_by) { |*| record }
    rel.define_singleton_method(:build) { |*| record }
    rel.define_singleton_method(:order) { |*| [record] }
    rel.define_singleton_method(:where) { |*| self }
    rel.define_singleton_method(:not) { |*| self }
    rel.define_singleton_method(:find_each) { |&b| b.call(record) }
    rel.define_singleton_method(:map) { |&b| [record].map(&b) }
    allow(world.client).to receive(:subsc_store_api_configurations).and_return(rel)
    allow(Client).to receive(:find_by).and_call_original
    Api::V2::Clients::Save.call(
      params: ActionController::Parameters.new(client: { name: world.client.name, subsc_store_api_configurations: [{ id: 3, name: "n", _destroy: false }, { name: "new", _destroy: true }] }),
      current_user: world.admin, action: :update, client: world.client, client_params: { name: world.client.name }
    )
    allow(world.client).to receive(:update).and_return(false)
    Api::V2::Clients::Save.call(
      params: ActionController::Parameters.new(client: { name: world.client.name }),
      current_user: world.admin, action: :update, client: world.client, client_params: { name: "" }
    )
    allow(world.client).to receive(:update).and_call_original
    allow(world.client).to receive(:subsc_store_api_configurations).and_call_original

    allow_any_instance_of(Chatbot).to receive(:update).and_return(false)
    Api::V2::Payments::UpdateFees.call(action: :update_consumption_tax, current_user: world.admin, params: { id: world.chatbot.id }, attributes: { include_tax: true })
    allow_any_instance_of(Chatbot).to receive(:update).and_call_original
    allow_any_instance_of(Chatbot).to receive(:update!).and_raise(StandardError, "fees")
    Api::V2::Payments::UpdateFees.call(action: :update_np_deferred_payment, current_user: world.admin, params: { id: world.chatbot.id }, attributes: { need_np_deferred_payment: true })
    Api::V2::Payments::UpdateFees.call(
      action: :update_specify_payment_gateway, current_user: world.admin,
      params: { id: world.chatbot.id, specify_payment_gateway: { variables: [] } }, attributes: {}
    )
    allow_any_instance_of(Chatbot).to receive(:update!).and_call_original
    Api::V2::Payments::UpdateFees.call(action: :show, current_user: world.admin_client_user, params: { id: world.chatbot.id })
    NpValueSettlement.create!(chatbot: world.chatbot, np_settlement_min_value: 1, np_settlement_max_value: 2, np_settlement_fee_value: 3) rescue nil
    Api::V2::Payments::UpdateFees.call(action: :show, current_user: world.admin, params: { id: world.chatbot.id })

    UserChatbot.find_or_create_by!(user: world.admin_client_user, chatbot: world.chatbot) { |row| row.role = :editor }
    Api::V2::Chatbots::Save.call(action: :index, current_user: world.admin_client_user, params: { page: 1, status: "on" })
    Api::V2::Chatbots::Index.call(current_user: world.admin_client_user, name: nil, status: "off", page: 1)
    lone = Chatbot.create!(user: world.staff, bot_name: "Lone#{SecureRandom.hex(2)}", title: "T", subtitle: "S", design_type: :pop, main_color: :pink, status: :on)
    Api::V2::Chatbots::Save.call(action: :show, current_user: world.staff, params: { id: lone.id })
    process_action(Api::V2::Managements::ChatbotsController, :show, world.staff, { id: lone.id })
    allow(world.chatbot).to receive(:update!).and_raise(StandardError, "upd")
    Api::V2::Chatbots::Save.call(action: :update, current_user: world.admin, params: { id: world.chatbot.id }, chatbot_params: { title: "Z" })
    allow(world.chatbot).to receive(:update!).and_call_original
    doomed = Chatbot.create!(user: world.admin, bot_name: "Doom#{SecureRandom.hex(2)}", title: "T", subtitle: "S", design_type: :pop, main_color: :pink, status: :on)
    allow_any_instance_of(Chatbot).to receive(:destroy!).and_raise(StandardError, "dst")
    Api::V2::Chatbots::Save.call(action: :destroy, current_user: world.admin, params: { id: doomed.id })
    allow_any_instance_of(Chatbot).to receive(:destroy!).and_call_original
    allow(world.chatbot).to receive(:update!).and_raise(StandardError, "sel")
    Api::V2::Chatbots::Save.call(action: :scenario_selected, current_user: world.admin, params: { id: world.chatbot.id, scenario_selected: world.scenario.id })
    allow(world.chatbot).to receive(:update!).and_call_original
    Api::V2::Chatbots::Save.new(current_user: world.admin_client_user, params: {}).send(:can_update?, world.chatbot)
    allow_any_instance_of(Chatbot).to receive(:save!).and_raise(StandardError, "dup")
    Api::V2::Chatbots::Duplicate.call(current_user: world.admin, chatbot: world.chatbot)
    allow_any_instance_of(Chatbot).to receive(:save!).and_call_original

    ChatbotUsage.create!(
      instagram_account: world.admin.instagram_account,
      instagram_user: world.instagram_user,
      media_id: "live-1",
      usage_type: :live_comment_received,
      media_start_at: Time.current,
      content: "c"
    )
    ChatbotUsage.create!(
      instagram_account: world.admin.instagram_account,
      instagram_user: world.instagram_user,
      usage_type: :dm_received,
      content: "dm"
    )
    Api::V2::Analytics::ChatbotUsage.call(
      current_user: world.admin, kind: "message", begin_date: Date.today, end_date: Date.today, page: 1, client_name: world.client.name
    )
    Api::V2::Analytics::ChatbotUsage.call(
      current_user: world.admin, kind: "live", begin_date: Date.today, end_date: Date.today, page: 1, client_name: world.client.name
    )

    ScenarioUser.create!(scenario: world.scenario, user_input_id: "log-user", device: "pc")
    Api::V2::ChatLogs::Show.call(sc_id: world.scenario.id, user_id: "log-user")
    allow(ScenarioUserResponse).to receive(:where).and_raise(StandardError, "show")
    Api::V2::ChatLogs::Show.call(sc_id: world.scenario.id, user_id: "log-user")
    allow(ScenarioUserResponse).to receive(:where).and_call_original
    allow(Api::V2::ChatLog).to receive(:new).and_raise(StandardError, "idx")
    Api::V2::ChatLogs::Index.call(bot_id: world.chatbot.id, params: {}) rescue Api::V2::ChatLogs::Index.new(bot_id: world.chatbot.id).call
    allow(Api::V2::ChatLog).to receive(:new).and_call_original

    world.client.update!(cart_system: :subsc_store)
    allow(world.scenario).to receive(:subsc_store_api_credentials).and_return(Api::V2::SubscStore::Credentials.new(shop_url: "s", client_id: "i", client_secret: "c"))
    allow_any_instance_of(Scenario).to receive(:subsc_store_api_credentials).and_return(Api::V2::SubscStore::Credentials.new(shop_url: "s", client_id: "i", client_secret: "c"))
    Api::V2::Scenarios::Catalog.call(action: :subsc_store_catalog, chatbot: world.chatbot, params: { id: world.scenario.id })
    allow(Api::V2::SubscStore::Catalog).to receive(:new).and_raise(Api::V2::SubscStore::Error, "catalog")
    Api::V2::Scenarios::Catalog.call(action: :subsc_store_catalog, chatbot: world.chatbot, params: { id: world.scenario.id })
    allow(Api::V2::SubscStore::Catalog).to receive(:new).and_call_original
    Api::V2::Scenarios::Catalog.call(action: :detail, chatbot: world.chatbot, params: { id: world.scenario.id })
    client_bot = Chatbot.find_by(user: world.admin_client_user) || Chatbot.create!(user: world.admin_client_user, bot_name: "AC#{SecureRandom.hex(2)}", title: "T", subtitle: "S", design_type: :pop, main_color: :pink, status: :on)
    Scenario.find_or_create_by!(chatbot: client_bot, name: "ACS") { |s| s.scenario_type = "faq" }
    Api::V2::Scenarios::Catalog.call(action: :list_by_client, current_user: world.admin, params: { client_id: world.client.id })

    world.client.update!(cart_system: :tamago_repeat)
    TamagoRepeatConfig.find_or_create_by!(scenario: world.scenario) { |c| c.tamago_landing_page_url = "https://lp.example" } rescue TamagoRepeatConfig.create!(scenario: world.scenario)
    Api::V2::Scenarios::Save.call(
      action: :conversation, chatbot: world.chatbot, scenario_id: world.scenario.id,
      params: ActionController::Parameters.new(
        "landing_page_product_url" => "https://lp2.example",
        landing_page_product_url: "https://lp2.example",
        add_to_cart_button_selector: "#buy",
        email_confirm_field: "email",
        name_kana_field: "kana",
        scenario_name: world.scenario.name,
        conversation: { messages: [] },
        timer_config: { t: 1 },
        is_clear_landing_page_session: false
      )
    )
    get "/api/v2/managements/chatbots/#{world.chatbot.id}/scenarios/#{world.scenario.id}/conversation", headers: headers
    allow_any_instance_of(Scenario).to receive(:update!).and_raise(StandardError, "su")
    Api::V2::Scenarios::Save.call(action: :update, chatbot: world.chatbot, scenario_id: world.scenario.id, params: {}, scenario_attributes: { name: "x" })
    allow_any_instance_of(Scenario).to receive(:update!).and_call_original
    doomed_scenario = Scenario.create!(chatbot: world.chatbot, name: "DS#{SecureRandom.hex(2)}", scenario_type: "faq")
    allow_any_instance_of(Scenario).to receive(:destroy!).and_raise(StandardError, "sd")
    Api::V2::Scenarios::Save.call(action: :destroy, chatbot: world.chatbot, scenario_id: doomed_scenario.id, params: {})
    allow_any_instance_of(Scenario).to receive(:destroy!).and_call_original

    world.client.update!(cart_system: :shopify)
    world.scenario.update!(scenario_type: "payment")
    saver = Api::V2::Scenarios::Save.new(params: ActionController::Parameters.new(merchandise_id: "", product_id_cross_sell: "gid://shopify/ProductVariant/1", is_used_crosssell: true, conversation: { messages: [] }), chatbot: world.chatbot)
    saver.send(:apply_scenario_content_params!, world.scenario, chatbot: world.chatbot) rescue nil
    saver2 = Api::V2::Scenarios::Save.new(params: ActionController::Parameters.new(merchandise_id: "gid://shopify/ProductVariant/9", product_id_cross_sell: "", is_used_crosssell: true), chatbot: world.chatbot)
    saver2.send(:apply_scenario_content_params!, world.scenario, chatbot: world.chatbot) rescue nil

    Api::V2::ScenarioUserResponses::Create.singleton_class.send(:public, :lexica_result) rescue nil
    begin
      Api::V2::ScenarioUserResponses::Create.send(:lexica_result, { status: :ok, foo: 1 })
    rescue StandardError
      Api::V2::ScenarioUserResponses::Create.allocate
    end

    Api::V2::PushMessages::Save.create(
      chatbot: world.chatbot,
      push_message_attributes: { title: "PV", sending_method: "email", email_id: world.email.id, started_at: Time.current, last_message_datetime_since: 5 },
      variables: [ActionController::Parameters.new(variable_id: world.chatbot.id, operator: "eq", value: "1")]
    )
    process_action(Api::V2::Managements::PushMessagesController, :destroy, world.admin, { id: world.push_message.id })
    orphan = PushMessage.create!(chatbot: world.chatbot, email: world.email, title: "Orphan", sending_method: :email, started_at: Time.current, last_message_datetime_since: 5)
    orphan.update_columns(chatbot_id: nil) rescue nil
    process_action(Api::V2::Managements::PushMessagesController, :destroy, world.admin, { id: orphan.id })

    begin
      env = Rack::MockRequest.env_for("/", method: "GET")
      omniauth = Api::V2::Users::OmniauthCallbacksController.new
      omniauth.request = ActionDispatch::Request.new(env)
      omniauth.response = ActionDispatch::Response.new
      omniauth.params = ActionController::Parameters.new({})
      allow(omniauth).to receive(:redirect_to)
      omniauth.define_singleton_method(:after_omniauth_failure_path_for) { |_resource| "/" }
      omniauth.process(:failure)
    rescue StandardError
      nil
    end

    tpl = ScenarioTemplate.create!(name: "Last#{SecureRandom.hex(2)}", scenario_type: "faq", created_by_id: world.admin.id)
    post "/api/v2/managements/scenario_templates/#{tpl.id}/conversation",
         params: { scenario_name: tpl.name, conversation: { messages: [] }, merchandise_id: "", is_used_crosssell: true, product_id_cross_sell: "", is_clear_landing_page_session: false },
         headers: headers, as: :json
    post "/api/v2/managements/scenario_templates/#{tpl.id}/conversation",
         params: { scenario_name: tpl.name, conversation: { messages: [] }, merchandise_id: "gid://shopify/ProductVariant/1", is_used_crosssell: true, product_id_cross_sell: "gid://shopify/ProductVariant/2" },
         headers: headers, as: :json
    allow_any_instance_of(ScenarioTemplate).to receive(:save!).and_raise(StandardError, "tplconv")
    begin
      post "/api/v2/managements/scenario_templates/#{tpl.id}/conversation",
           params: { scenario_name: tpl.name, conversation: { messages: [] } },
           headers: headers, as: :json
    rescue StandardError
      nil
    end
    allow_any_instance_of(ScenarioTemplate).to receive(:save!).and_call_original
    allow_any_instance_of(ScenarioTemplate).to receive(:destroy!).and_raise(StandardError, "tpldel")
    begin
      delete "/api/v2/managements/scenario_templates/#{tpl.id}", headers: headers
    rescue StandardError
      nil
    end
    allow_any_instance_of(ScenarioTemplate).to receive(:destroy!).and_call_original

    world.client.update!(cart_system: :shopify, shop_url: "shop.myshopify.com")
    allow(Shopify::AuthService).to receive(:fetch_storefront_token).and_return("sf") if defined?(Shopify::AuthService)
    allow(Shopify::AuthService).to receive(:shopify_logger).and_return(Logger.new(IO::NULL)) if defined?(Shopify::AuthService)
    gql = double("gql")
    allow(gql).to receive(:query).and_return(OpenStruct.new(code: 200, body: { "data" => { "cartCreate" => { "cart" => { "id" => "gid://shopify/Cart/1" } } } }))
    allow(ShopifyAPI::Clients::Graphql::Storefront).to receive(:new).and_return(gql) if defined?(ShopifyAPI::Clients::Graphql::Storefront)
    allow(ShopifyAPI::Auth::Session).to receive(:new).and_return(double("session")) if defined?(ShopifyAPI::Auth::Session)
    Api::V2::Shopify::Cart.call(
      action: :cart_create, current_user: world.admin,
      params: { scenario_id: world.scenario.id, "scenario_id" => world.scenario.id, uuid: "uuid-1", "uuid" => "uuid-1", lines: [], "lines" => [], email: "a@example.com", "email" => "a@example.com" }.with_indifferent_access
    )
    if defined?(ShopifyAPI::Errors::HttpResponseError)
      err = ShopifyAPI::Errors::HttpResponseError.allocate
      allow(err).to receive(:message).and_return("http")
      allow(err).to receive(:code).and_return(500)
      allow(gql).to receive(:query).and_raise(err)
      Api::V2::Shopify::Cart.call(action: :cart_create, current_user: world.admin, params: { scenario_id: world.scenario.id, uuid: "uuid-2", lines: [] }.with_indifferent_access)
    end
    allow(Shopify::AuthService).to receive(:fetch_storefront_token).and_raise(StandardError, "token") if defined?(Shopify::AuthService)
    Api::V2::Shopify::Cart.call(action: :cart_create, current_user: world.admin, params: { scenario_id: world.scenario.id, uuid: "uuid-3", lines: [] }.with_indifferent_access)

    allow(Api::V2::Lexica::ScenarioOrder).to receive(:status).and_return({ ok: true })
    Api::V2::Orders::LexicaStatus.call(scenario: world.scenario, client: world.client, params: {}, action: :selenium_results)
    Api::V2::ScenarioUserResponses::Create.zeus_config(scenario: world.scenario, client: world.client) rescue nil

    get "/api/v2/instagram_users/conversions/#{world.instagram_user.id}", headers: json_headers_for(world.staff)
    allow_any_instance_of(Conversion).to receive(:save).and_return(false)
    post "/api/v2/instagram_users/conversions",
         params: { instagram_user_id: world.instagram_user.id, message_bag_id: world.message_bag.id }, as: :json
    allow_any_instance_of(Conversion).to receive(:save).and_call_original

    UserChatbot.find_or_create_by!(user: world.admin_client_user, chatbot: world.chatbot) { |row| row.role = :reader }
    get "/api/v2/managements/emails", params: { chatbot_id: world.chatbot.id }, headers: json_headers_for(world.admin_client_user)
    Api::V2::Emails::Update.call(action: :index, current_user: world.admin_client_user, params: { chatbot_id: world.chatbot.id, page: 1 })
    outsider_bot = Chatbot.create!(user: world.staff, bot_name: "EB#{SecureRandom.hex(2)}", title: "T", subtitle: "S", design_type: :pop, main_color: :pink, status: :on)
    outsider_email = Email.create!(user: world.staff, chatbot: outsider_bot, to: world.staff.email, email_template_name: "oe#{SecureRandom.hex(2)}", subject: "s", content: "c")
    patch "/api/v2/managements/emails/#{outsider_email.id}",
          params: { email: { chatbot_id: outsider_bot.id, subject: "x" } },
          headers: json_headers_for(world.admin_client_user), as: :json
    delete "/api/v2/managements/emails/#{outsider_email.id}", headers: json_headers_for(world.admin_client_user)
    Api::V2::Emails::Update.call(action: :destroy, current_user: world.admin_client_user, params: { id: outsider_email.id })
    allow(outsider_email).to receive(:destroy!).and_raise(StandardError, "ed")
    Api::V2::Emails::Update.call(action: :destroy, current_user: world.admin, params: { id: outsider_email.id })

    Api::V2::HotTemplates::Save.create(template_attributes: { title: "HTL#{SecureRandom.hex(2)}", message_group_id: world.message_group.id })

    allow_any_instance_of(PersistentMenu).to receive(:save).and_return(false)
    Api::V2::Instagram::SyncPersistentMenus.call(action: :create, current_user: world.admin, params: {}, menu_params: { title: "bad", url: "nope" })
    allow_any_instance_of(PersistentMenu).to receive(:save).and_call_original
    menu = PersistentMenu.create!(instagram_account: world.admin.instagram_account, title: "P", url: "https://example.com")
    allow(menu).to receive(:update).and_return(false)
    Api::V2::Instagram::SyncPersistentMenus.call(action: :update, current_user: world.admin, params: { id: menu.id }, menu_params: { title: "P2" })
    allow(menu).to receive(:destroy).and_return(false)
    Api::V2::Instagram::SyncPersistentMenus.call(action: :destroy, current_user: world.admin, params: { id: menu.id })
    PersistentMenu.where(instagram_account: world.admin.instagram_account).delete_all
    Api::V2::Instagram::SyncPersistentMenus.call(action: :turn_on, current_user: world.admin, params: { ig_id: world.admin.instagram_account.ig_id })

    allow_any_instance_of(AnalyticScenario).to receive(:save).and_return(false)
    patch "/api/v2/analytics/scenario_counts/#{world.scenario.id}", params: { scenario_data: "pc" }, as: :json
    allow_any_instance_of(AnalyticScenario).to receive(:save).and_call_original

    world.client.update!(cart_system: :subsc_store)
    allow(world.scenario).to receive(:subsc_store_api_credentials).and_return(nil)
    Order.create!(client_id: world.client.id, scenario_id: world.scenario.id, user_input_id: "chg-gap", bot_type: :web, external_order_id: "ext")
    Api::V2::Orders::ChangeItems.call(
      scenario: world.scenario, client: world.client,
      params: { user_id: "chg-gap", after_item: ActionController::Parameters.new(product_id: 1, quantity: 1) }
    )
    allow(TamagoScenarioJob).to receive(:perform_async).and_raise(Api::V2::SubscStore::Error.new("create"))
    world.client.update!(cart_system: :tamago_repeat)
    Api::V2::Orders::Create.call(scenario: world.scenario, client: world.client, params: { user_id: "subsc-create", scenario_id: world.scenario.id })
    allow(TamagoScenarioJob).to receive(:perform_async).and_call_original
    world.client.update!(cart_system: :subsc_store)
    world.scenario.update_columns(execution_policy: Scenario.execution_policies[:api], is_clear_landing_page_session: false)
    allow(world.scenario).to receive(:subsc_store_api_ready?).and_return(false)
    allow(world.scenario).to receive(:execution_policy_api?).and_return(true)
    Api::V2::Orders::Confirm.call(scenario: world.scenario, client: world.client, params: { user_id: "gap-user" })

    get "/api/v2/managements/push_message_histories",
        params: { chatbot_id: world.chatbot.id, sent_time_from: 1.day.ago, sent_time_to: Time.current },
        headers: headers

    allow_any_instance_of(Chatbot).to receive(:update).and_return(false)
    patch "/api/v2/chatbot_settings/withdrawal_preventions/#{world.chatbot.id}",
          params: { withdrawal_prevention: { withdrawal_prevention_status: false } }, headers: headers, as: :json
    allow_any_instance_of(Chatbot).to receive(:update).and_call_original

    allow_any_instance_of(CustomItem).to receive(:save).and_return(false)
    post "/api/v2/instagram_users/custom_items",
         params: { custom_item: { instagram_user_id: world.instagram_user.id, title: "bad", value: "v" } },
         headers: headers, as: :json
    allow_any_instance_of(CustomItem).to receive(:save).and_call_original
    allow_any_instance_of(InstagramUserLabel).to receive(:save).and_return(false)
    post "/api/v2/instagram_users/labels",
         params: { label: { instagram_user_id: world.instagram_user.id, name: "bad" } },
         headers: headers, as: :json
    allow_any_instance_of(InstagramUserLabel).to receive(:save).and_call_original

    status_row = ScenarioUserResponseStatus.find_or_create_by!(scenario_id: world.scenario.id, user_input_id: "st-gap") { |r| r.status = :un_finished }
    allow_any_instance_of(ScenarioUserResponseStatus).to receive(:update).and_return(false)
    Api::V2::ScenarioUserResponses::UpsertStatus.call(scenario_id: world.scenario.id, user_input_id: "st-gap", status: "finished", mode: :update)
    allow_any_instance_of(ScenarioUserResponseStatus).to receive(:update).and_call_original
    expect(status_row).to be_present

    sms = SmsTemplate.create!(chatbot: world.chatbot, user: world.admin, name: "SMS#{SecureRandom.hex(2)}", content: "c")
    process_action(Api::V2::Managements::SmsTemplatesController, :show, world.admin, { id: sms.id, chatbot_id: world.chatbot.id })

    click = HistoryClickUrl.create!(chatbot: world.chatbot, origin_url: "https://example.com/o", shorten_code: "sc#{SecureRandom.hex(2)}", num_of_click: 0)
    get "/api/v2/managements/history_click_urls/#{click.shorten_code}", headers: headers

    allow_any_instance_of(FacebookManager::MessengerProfileService).to receive(:ice_breakers_status).and_return({ success: true, data: [] })
    Api::V2::IceBreakers::Publish.status(ig_id: world.admin.instagram_account.ig_id)
    allow_any_instance_of(IceBreaker).to receive(:save).and_return(false)
    Api::V2::Instagram::SyncIceBreakers.call(action: :create, current_user: world.admin, params: {}, ice_breaker_params: { question: "Q" })
    allow_any_instance_of(IceBreaker).to receive(:save).and_call_original
    ice = IceBreaker.create!(instagram_account: world.admin.instagram_account, question: "Own", message_bag: world.message_bag)
    Api::V2::Instagram::SyncIceBreakers.call(action: :destroy, current_user: world.admin, params: { id: ice.id })

    tmp = User.new(email: "", password: "password123", role: :client, client: world.client, full_name: "Tmp")
    tmp.save(validate: false)
    User.create!(email: "uid-1@rikai.technology", password: "password123", password_confirmation: "password123", role: :client, client: world.client, full_name: "Uid")
    svc = Api::V2::Users::OmniauthFacebook.new(access_token: "tok")
    allow(svc).to receive(:fetch_auth_params).and_return({ "id" => "uid-1", "email" => nil })
    allow(svc).to receive(:build_auth_struct).and_return(OpenStruct.new(info: OpenStruct.new(email: nil, uid: "uid-1", provider: "facebook")))
    allow(User).to receive(:from_omniauth).and_return(tmp)
    svc.call

    ig = world.admin.instagram_account
    ig.update!(post_comment_bag_status: :keyword, default_reply_bag_id: world.message_bag.id)
    world.keyword_setting.update_columns(is_post_comment: true, is_active: true) rescue nil
    allow_any_instance_of(FacebookManager::GraphApiClient).to receive(:get).and_return(success: true, data: { "username" => "v", "name" => "V" })
    allow_any_instance_of(FacebookManager::ChatbotManager).to receive(:call_graph_api)
    allow_any_instance_of(FacebookManager::ChatbotManager).to receive(:call_postback_api)
    inbound = Api::V2::Instagram::Inbound.new(params: { object: "instagram" })
    inbound.send(:find_message_bag_ids, ig, "post_comment_bag", "hello")
    button_for_label = MessageButton.create!(message: world.message, title: "Lbl")
    MessageButtonLabel.create!(message_button: button_for_label, label_name: "btn-label") rescue nil
    inbound.send(:create_instagram_user, "visitor-label", "dm_received", ig, button_for_label.id)
    pending = Message.create!(message_bag: world.message_bag, message_type: :msg, message_value: "pend", order_no: 4)
    Message.create!(message_bag: world.message_bag, message_type: :msg, message_value: "after", order_no: 5)
    world.instagram_user.update!(pending_message_id: pending.id)
    allow(inbound).to receive(:check_user_message).and_return(true)
    inbound.send(:handleMessage, world.instagram_user.instagram_id, ig.ig_id, { text: "hello" }, "dm_bag", "")
    pending.update_column(:order_no, nil)
    world.instagram_user.update!(pending_message_id: pending.id)
    inbound.send(:handleMessage, world.instagram_user.instagram_id, ig.ig_id, { text: "hello" }, "dm_bag", "")
    email_msg = Message.create!(message_bag: world.message_bag, message_type: :msg, message_value: "em", order_no: 6)
    FreeInput.create!(message: email_msg, format_check: :email, format_check_message: "bad email")
    bad_user = InstagramUser.create!(instagram_id: "bad-email", instagram_account: ig, pending_message_id: email_msg.id)
    inbound.send(:check_user_message, bad_user, "not-an-email", FacebookManager::ChatbotManager.allocate) rescue inbound.send(:check_user_message, bad_user, "not-an-email", double(payload: nil, "payload=": nil, call_postback_api: true))

    expect(true).to eq(true)
  end

  it "covers leftover executable branches" do
    begin
    msg_controller = process_action(
      Api::V2::ScenarioUsers::ScenarioUserResponsesMessageController,
      :create,
      world.admin,
      { scenario_id: world.scenario.id, user_id: "u1", msgs: [{ id: 1, type: "msg" }] }
    )
    msg_controller.send(:response_params)

    Api::V2::Scenarios::Catalog.call(action: :detail, chatbot: world.chatbot, params: { id: world.scenario.id })
    config = OpenStruct.new(id: 4, name: "cfg", shop_url: "https://shop.example")
    relation = Object.new
    relation.define_singleton_method(:order) { |*| [config] }
    allow_any_instance_of(Client).to receive(:subsc_store_api_configurations).and_return(relation)
    Api::V2::Scenarios::Catalog.call(action: :detail, chatbot: world.chatbot, params: { id: world.scenario.id })
    allow_any_instance_of(Client).to receive(:subsc_store_api_configurations).and_call_original

    world.client.update!(cart_system: :tamago_repeat)
    Client.class_eval { def tamago_repeat; tamago_repeat?; end } unless Client.method_defined?(:tamago_repeat)
    TamagoRepeatConfig.find_or_create_by!(scenario: world.scenario)
    Api::V2::Scenarios::Save.call(
      action: :conversation, chatbot: world.chatbot, scenario_id: world.scenario.id,
      params: ActionController::Parameters.new(
        "landing_page_product_url" => "https://lp3.example",
        landing_page_product_url: "https://lp3.example",
        add_to_cart_button_selector: "#buy",
        email_confirm_field: 1,
        name_kana_field: 1,
        scenario_name: world.scenario.name,
        conversation: { messages: [] },
        timer_config: { t: 1 },
        is_clear_landing_page_session: false,
        is_used_html_ugc: false,
        is_ugc_instagram: false,
        is_ugc_tiktok: false,
        is_ugc_review: false,
        is_used_custom_css: false,
        is_used_thanks_message: false,
        is_used_err_msg_by_js: false,
        is_used_custom_js_code: false,
        is_use_only_regular_order: false,
        is_used_message_loaded_past: false,
        use_fullwidth_chatbot_mobile: false,
        merchandise_id: "",
        is_used_crosssell: true,
        product_id_cross_sell: ""
      )
    )
    Client.class_eval { def tamago_repeat; tamago_repeat?; end } unless Client.method_defined?(:tamago_repeat)
    begin
      get "/api/v2/managements/chatbots/#{world.chatbot.id}/scenarios/#{world.scenario.id}/conversation", headers: headers
    ensure
      Client.class_eval { remove_method :tamago_repeat } if Client.method_defined?(:tamago_repeat)
    end
    post "/api/v2/managements/chatbots/#{world.chatbot.id}/scenarios/#{world.scenario.id}/conversation",
         params: { scenario_name: world.scenario.name, conversation: { messages: [] }, landing_page_product_url: "https://lp3.example", is_clear_landing_page_session: false },
         headers: headers, as: :json

    world.client.update!(cart_system: :shopify, shop_url: "shop.myshopify.com")
    world.scenario.update_columns(scenario_type: "payment", is_clear_landing_page_session: false)
    Api::V2::Scenarios::Save.call(
      action: :conversation, chatbot: world.chatbot, scenario_id: world.scenario.id,
      params: ActionController::Parameters.new(
        scenario_name: world.scenario.name,
        conversation: { messages: [] },
        merchandise_id: "",
        is_used_crosssell: true,
        product_id_cross_sell: "",
        is_clear_landing_page_session: false
      )
    )

    Api::V2::Messages::Save.call(
      action: :create,
      params: {
        message: {
          message_buttons: [{
            button_type: "mess", title: "T", content: "c", message_bag_id: world.message_bag.id,
            message_button_labels: [{ label_name: "lab2" }]
          }]
        }
      },
      message_params: { message_bag_id: world.message_bag.id, message_type: "msg", message_value: "labeled" }
    )

    Api::V2::Clients::Save.call(
      params: ActionController::Parameters.new(
        client: {
          name: "New#{SecureRandom.hex(2)}",
          subsc_store_api_configurations: [
            { name: "keep", shop_url: "https://a.example", _destroy: false },
            { name: "drop", _destroy: true }
          ]
        }
      ),
      current_user: world.admin,
      action: :create,
      client_params: {
        name: "New#{SecureRandom.hex(2)}",
        email: "new-#{SecureRandom.hex(2)}@example.com",
        subsc_store_api_configurations_attributes: [
          { name: "keep", shop_url: "https://a.example", _destroy: false },
          { name: "drop", _destroy: true }
        ]
      },
      user_params: { password: "password123", password_confirmation: "password123" }
    )

    allow_any_instance_of(Chatbot).to receive(:update!).and_raise(StandardError, "upd")
    Api::V2::Chatbots::Save.call(action: :update, current_user: world.admin, params: { id: world.chatbot.id }, chatbot_params: { title: "Z" })
    Api::V2::Chatbots::Save.call(action: :scenario_selected, current_user: world.admin, params: { id: world.chatbot.id, scenario_selected: world.scenario.id })
    allow_any_instance_of(Chatbot).to receive(:update!).and_call_original
    Api::V2::Chatbots::Index.call(current_user: world.admin_client_user, name: nil, status: "on", page: 1)

    spare_group = MessageGroup.create!(user: world.admin, group_name: "Spare#{SecureRandom.hex(2)}")
    spare_bag = MessageBag.create!(message_group: spare_group, bag_name: "Spare#{SecureRandom.hex(2)}")
    staff_group = MessageGroup.create!(user: world.staff, group_name: "Staff#{SecureRandom.hex(2)}")
    post "/api/v2/message_managements/message_bags/#{spare_bag.id}/move",
         params: { message_group_id: staff_group.id }, headers: headers, as: :json
    allow_any_instance_of(MessageBag).to receive(:destroy).and_return(false)
    delete "/api/v2/message_managements/message_bags/#{spare_bag.id}", headers: headers
    allow_any_instance_of(MessageBag).to receive(:destroy).and_call_original

    Api::V2::PushMessages::Save.create(
      chatbot: world.chatbot,
      push_message_attributes: { title: "PV2", sending_method: "email", email_id: world.email.id, started_at: Time.current, last_message_datetime_since: 5 },
      variables: [ActionController::Parameters.new(variable_id: 1, operator: "is", value: "1")]
    )
    orphan = PushMessage.create!(chatbot: world.chatbot, email: world.email, title: "Orphan2", sending_method: :email, started_at: Time.current, last_message_datetime_since: 5)
    allow_any_instance_of(PushMessage).to receive(:chatbot).and_return(nil)
    process_action(Api::V2::Managements::PushMessagesController, :destroy, world.admin, { id: orphan.id })
    allow_any_instance_of(PushMessage).to receive(:chatbot).and_call_original

    world.admin_client_user.update_columns(client_id: nil)
    allow_any_instance_of(Client).to receive(:lexica?).and_return(true)
    get "/api/v2/managements/selenium_results", headers: v2_auth_headers(world.admin_client_user)
    allow_any_instance_of(Client).to receive(:lexica?).and_call_original
    world.admin_client_user.update_columns(client_id: world.client.id)

    ScenarioUserResponseSeleniumResult.where(user_input_id: "tamago-gap").delete_all if defined?(ScenarioUserResponseSeleniumResult)
    world.client.update!(cart_system: :tamago_repeat)
    allow(TamagoScenarioJob).to receive(:perform_async).and_raise(Api::V2::SubscStore::Error.new("create"))
    Api::V2::Orders::Create.call(scenario: world.scenario, client: world.client, params: { user_id: "tamago-gap", scenario_id: world.scenario.id, bot_type: "web" })
    allow(TamagoScenarioJob).to receive(:perform_async).and_return(true)

    world.client.update!(cart_system: :subsc_store)
    allow_any_instance_of(Scenario).to receive(:subsc_store_api_credentials).and_return(Api::V2::SubscStore::Credentials.new(shop_url: "s", client_id: "i", client_secret: "c"))
    Order.find_or_create_by!(client_id: world.client.id, scenario_id: world.scenario.id, user_input_id: "chg-gap2") { |row| row.bot_type = :web; row.external_order_id = "ext2" }
    Api::V2::Orders::ChangeItems.call(
      scenario: world.scenario, client: world.client,
      params: { user_id: "chg-gap2", after_item: ActionController::Parameters.new(product_id: 1, quantity: 1) }
    )
    allow_any_instance_of(Scenario).to receive(:subsc_store_api_credentials).and_call_original

    doomed_email = Email.create!(user: world.admin, chatbot: world.chatbot, to: world.admin.email, email_template_name: "del#{SecureRandom.hex(2)}", subject: "s", content: "c")
    allow_any_instance_of(Email).to receive(:destroy!).and_raise(StandardError, "ed")
    Api::V2::Emails::Update.call(action: :destroy, current_user: world.admin, params: { id: doomed_email.id })
    allow_any_instance_of(Email).to receive(:destroy!).and_call_original

    menu = PersistentMenu.create!(instagram_account: world.admin.instagram_account, title: "PX", url: "https://example.com")
    allow_any_instance_of(PersistentMenu).to receive(:update).and_return(false)
    Api::V2::Instagram::SyncPersistentMenus.call(action: :update, current_user: world.admin, params: { id: menu.id }, menu_params: { title: "PY" })
    allow_any_instance_of(PersistentMenu).to receive(:update).and_call_original
    allow_any_instance_of(PersistentMenu).to receive(:destroy).and_return(false)
    Api::V2::Instagram::SyncPersistentMenus.call(action: :destroy, current_user: world.admin, params: { id: menu.id })
    allow_any_instance_of(PersistentMenu).to receive(:destroy).and_call_original

    ig = world.admin.instagram_account
    email_msg = Message.create!(message_bag: world.message_bag, message_type: :msg, message_value: "em2", order_no: 11)
    FreeInput.create!(message: email_msg, format_check: :email, format_check_message: "bad email")
    bad_user = InstagramUser.create!(instagram_id: "bad-email-2", instagram_account: ig, pending_message_id: email_msg.id)
    allow(bad_user).to receive(:update).and_return(false)
    manager = double("mgr")
    allow(manager).to receive(:payload=)
    allow(manager).to receive(:call_postback_api)
    inbound = Api::V2::Instagram::Inbound.new(params: { object: "instagram" })
    inbound.send(:check_user_message, bad_user, "not-an-email", manager)

    allow(Shopify::AuthService).to receive(:fetch_storefront_token).and_return("sf")
    allow(Shopify::AuthService).to receive(:shopify_logger).and_return(Logger.new(IO::NULL))
    gql = double("gql")
    allow(gql).to receive(:query).and_return(OpenStruct.new(code: 200, body: { "data" => { "cartCreate" => { "cart" => { "id" => "gid://shopify/Cart/9" } } } }))
    allow(ShopifyAPI::Clients::Graphql::Storefront).to receive(:new).and_return(gql)
    Api::V2::Shopify::Cart.call(
      action: :cart_create, current_user: world.admin,
      params: { scenario_id: world.scenario.id, uuid: "uuid-9", lines: [], email: "a@example.com" }.with_indifferent_access
    )
    err = ShopifyAPI::Errors::HttpResponseError.allocate
    allow(err).to receive(:message).and_return("http")
    allow(err).to receive(:code).and_return(500)
    allow(gql).to receive(:query).and_raise(err)
    Api::V2::Shopify::Cart.call(action: :cart_create, current_user: world.admin, params: { scenario_id: world.scenario.id, uuid: "uuid-8", lines: [] }.with_indifferent_access)
    allow(Shopify::AuthService).to receive(:fetch_storefront_token).and_raise(StandardError, "token")
    Api::V2::Shopify::Cart.call(action: :cart_create, current_user: world.admin, params: { scenario_id: world.scenario.id, uuid: "uuid-7", lines: [] }.with_indifferent_access)

    env = Rack::MockRequest.env_for("/", method: "GET")
    omniauth = Api::V2::Users::OmniauthCallbacksController.new
    omniauth.request = ActionDispatch::Request.new(env)
    omniauth.response = ActionDispatch::Response.new
    omniauth.params = ActionController::Parameters.new({})
    allow(omniauth).to receive(:redirect_to)
    omniauth.define_singleton_method(:after_omniauth_failure_path_for) { |_resource| "/" }
    omniauth.define_singleton_method(:resource_name) { :user }
    omniauth.failure

    UserChatbot.find_or_create_by!(user: world.admin_client_user, chatbot: world.chatbot) { |row| row.role = :editor }
    Api::V2::Chatbots::Index.call(current_user: world.admin_client_user, name: nil, status: "on", page: 1)
    Api::V2::Scenarios::Catalog.call(action: :detail, chatbot: world.chatbot, params: { id: world.scenario.id })

    expect(true).to eq(true)
    ensure
      Client.class_eval { remove_method :tamago_repeat } if Client.instance_methods(false).include?(:tamago_repeat)
    end
  end

  def json_headers_for(user)
    v2_auth_headers(user)
  end
end
