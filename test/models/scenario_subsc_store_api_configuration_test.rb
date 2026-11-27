require "test_helper"

class ScenarioSubscStoreApiConfigurationTest < ActiveSupport::TestCase
  test "requires configuration when subsc store api only" do
    skip "Requires DB fixtures for Client/Chatbot/Scenario" unless defined?(Client) && Client.table_exists?

    client = Client.new(
      name: "subsc-test-#{SecureRandom.hex(4)}",
      cart_system: :subsc_store
    )
    client.subsc_store_api_configurations.build(
      name: "デフォルト",
      shop_url: "shop.example.com",
      api_client_id: "cid",
      api_client_secret: "secret"
    )
    unless client.save
      skip "Client could not be saved without full required fields: #{client.errors.full_messages.join(', ')}"
    end

    config = client.subsc_store_api_configurations.first

    user = User.new(email: "subsc-#{SecureRandom.hex(4)}@example.com", password: "password", password_confirmation: "password", role: "admin_client", client_id: client.id)
    unless user.save
      skip "User could not be saved: #{user.errors.full_messages.join(', ')}"
    end

    chatbot = Chatbot.new(user_id: user.id, title: "bot")
    unless chatbot.save
      skip "Chatbot could not be saved: #{chatbot.errors.full_messages.join(', ')}"
    end

    scenario = Scenario.new(
      name: "scenario-#{SecureRandom.hex(4)}",
      chatbot_id: chatbot.id,
      scenario_type: "payment",
      order_execution_mode: :api_only
    )
    assert_not scenario.valid?
    assert scenario.errors[:subsc_store_api_configuration_id].present?

    scenario.subsc_store_api_configuration_id = config.id
    assert scenario.valid?, scenario.errors.full_messages.join(", ")
    assert_not scenario.subsc_store_product_config_complete?

    scenario.extra_config_hash = {
      "subsc_store" => {
        "item_kind" => "products",
        "merchandise_id" => "1001"
      }
    }
    assert scenario.subsc_store_product_config_complete?
  end
end
