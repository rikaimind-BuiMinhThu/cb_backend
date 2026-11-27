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
end
