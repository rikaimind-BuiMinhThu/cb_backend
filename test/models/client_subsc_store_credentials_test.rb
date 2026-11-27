require "test_helper"

class ClientSubscStoreCredentialsTest < ActiveSupport::TestCase
  test "requires_subsc_store_api_credentials? when cart is subsc_store" do
    client = Client.new(cart_system: :subsc_store)
    assert client.requires_subsc_store_api_credentials?

    client.cart_system = :shopify
    assert_not client.requires_subsc_store_api_credentials?
  end

  test "subsc_store without configs is invalid" do
    client = Client.new(
      name: "subsc-invalid-#{SecureRandom.hex(4)}",
      cart_system: :subsc_store
    )
    assert_not client.valid?
    assert client.errors[:base].any? { |msg| msg.include?("API設定") }
  end
end
