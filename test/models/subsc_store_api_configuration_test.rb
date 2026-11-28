require "test_helper"

class SubscStoreApiConfigurationTest < ActiveSupport::TestCase
  test "credentials_complete? requires all fields" do
    record = SubscStoreApiConfiguration.new(
      name: "店舗A",
      shop_url: "shop.example.com",
      api_client_id: "cid",
      api_client_secret: "secret"
    )
    assert record.credentials_complete?

    record.api_client_secret = ""
    assert_not record.credentials_complete?
  end

  test "as_credentials maps api fields" do
    record = SubscStoreApiConfiguration.new(
      name: "店舗A",
      shop_url: "shop.example.com",
      api_client_id: "cid",
      api_client_secret: "secret"
    )
    credentials = record.as_credentials
    assert_equal "shop.example.com", credentials.shop_url
    assert_equal "cid", credentials.client_id
    assert_equal "secret", credentials.client_secret
  end

  test "as_admin_json masks api_client_secret" do
    record = SubscStoreApiConfiguration.new(
      name: "店舗A",
      shop_url: "shop.example.com",
      api_client_id: "cid",
      api_client_secret: "plain-secret"
    )
    json = record.as_admin_json
    assert_equal SubscStoreApiConfiguration::MASKED_SECRET, json[:api_client_secret]
    assert_equal true, json[:api_client_secret_set]
    assert_not_equal "plain-secret", json[:api_client_secret]
  end

  test "blank_or_masked_secret? detects placeholder" do
    assert SubscStoreApiConfiguration.blank_or_masked_secret?("")
    assert SubscStoreApiConfiguration.blank_or_masked_secret?(SubscStoreApiConfiguration::MASKED_SECRET)
    assert_not SubscStoreApiConfiguration.blank_or_masked_secret?("real-secret")
  end

  test "attr_encrypted stores ciphertext not plaintext" do
    record = SubscStoreApiConfiguration.new(
      name: "店舗A",
      shop_url: "shop.example.com",
      api_client_id: "plain-client-id",
      api_client_secret: "plain-client-secret"
    )

    assert_equal "plain-client-id", record.api_client_id
    assert_equal "plain-client-secret", record.api_client_secret
    assert record.encrypted_api_client_id.present?
    assert record.encrypted_api_client_secret.present?
    assert_not_equal "plain-client-id", record.encrypted_api_client_id
    assert_not_equal "plain-client-secret", record.encrypted_api_client_secret
  end

  test "usage_summary is deletable when unused" do
    record = SubscStoreApiConfiguration.new(
      name: "店舗A",
      shop_url: "shop.example.com",
      api_client_id: "cid",
      api_client_secret: "secret"
    )
    record.define_singleton_method(:scenario_usage_count) { 0 }
    record.define_singleton_method(:order_usage_count) { 0 }

    summary = record.usage_summary
    assert_equal true, summary[:deletable]
    assert_nil summary[:message]
    assert_equal 0, summary[:scenario_count]
    assert_equal 0, summary[:order_count]
  end

  test "usage_summary blocks delete when linked to scenarios" do
    record = SubscStoreApiConfiguration.new(
      name: "店舗A",
      shop_url: "shop.example.com",
      api_client_id: "cid",
      api_client_secret: "secret"
    )
    record.define_singleton_method(:scenario_usage_count) { 2 }
    record.define_singleton_method(:order_usage_count) { 0 }

    summary = record.usage_summary
    assert_equal false, summary[:deletable]
    assert_includes summary[:message], "シナリオ2件"
    assert_equal 2, summary[:scenario_count]
  end

  test "ensure_not_in_use! aborts destroy when in use" do
    record = SubscStoreApiConfiguration.new(
      name: "店舗A",
      shop_url: "shop.example.com",
      api_client_id: "cid",
      api_client_secret: "secret"
    )
    record.define_singleton_method(:scenario_usage_count) { 1 }
    record.define_singleton_method(:order_usage_count) { 0 }

    assert_throws(:abort) { record.ensure_not_in_use! }
    assert record.errors[:base].present?
  end
end
