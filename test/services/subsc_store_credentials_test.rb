require "test_helper"
require_relative "../../app/services/subsc_store/credentials"

class SubscStoreCredentialsTest < ActiveSupport::TestCase
  test "from configuration uses api_client fields" do
    source = OpenStruct.new(
      shop_url: "shop.example.com",
      api_client_id: "cid",
      api_client_secret: "secret"
    )

    credentials = Api::V2::SubscStore::Credentials.from(source)

    assert_equal "shop.example.com", credentials.shop_url
    assert_equal "cid", credentials.client_id
    assert_equal "secret", credentials.client_secret
    assert credentials.complete?
  end

  test "from client-like object uses client_id fields" do
    source = OpenStruct.new(
      shop_url: "shop.example.com",
      client_id: "legacy-cid",
      client_secret: "legacy-secret"
    )

    credentials = Api::V2::SubscStore::Credentials.from(source)

    assert_equal "legacy-cid", credentials.client_id
    assert_equal "legacy-secret", credentials.client_secret
  end

  test "incomplete when blank fields" do
    credentials = Api::V2::SubscStore::Credentials.new(
      shop_url: "",
      client_id: "cid",
      client_secret: "secret"
    )

    assert_not credentials.complete?
  end
end
