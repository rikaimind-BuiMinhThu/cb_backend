require "test_helper"
require_relative "../../app/services/subsc_store/error"
require_relative "../../app/services/subsc_store/http_client"

class SubscStoreHttpClientTest < ActiveSupport::TestCase
  test "api_base_url keeps http for loopback with port" do
    assert_equal "http://127.0.0.1:4010/api/v1", Api::V2::SubscStore::HttpClient.api_base_url("http://127.0.0.1:4010")
    assert_equal "http://localhost:4010/api/v1", Api::V2::SubscStore::HttpClient.api_base_url("http://localhost:4010")
  end

  test "api_base_url keeps http for Docker Desktop host gateway" do
    assert_equal(
      "http://host.docker.internal:4010/api/v1",
      Api::V2::SubscStore::HttpClient.api_base_url("http://host.docker.internal:4010")
    )
  end

  test "api_base_url uses https for remote hosts" do
    assert_equal "https://shop.example.com/api/v1", Api::V2::SubscStore::HttpClient.api_base_url("shop.example.com")
    assert_equal "https://shop.example.com/api/v1", Api::V2::SubscStore::HttpClient.api_base_url("https://shop.example.com")
    assert_equal "https://shop.example.com/api/v1", Api::V2::SubscStore::HttpClient.api_base_url("http://shop.example.com")
  end

  test "api_base_url allows bare loopback host as http" do
    assert_equal "http://127.0.0.1:4010/api/v1", Api::V2::SubscStore::HttpClient.api_base_url("127.0.0.1:4010")
    assert_equal "http://localhost:4010/api/v1", Api::V2::SubscStore::HttpClient.api_base_url("localhost:4010")
  end
end
