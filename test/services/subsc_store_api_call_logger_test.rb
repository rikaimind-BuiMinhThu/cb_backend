require "test_helper"
require_relative "../../app/services/subsc_store/api_call_logger"

class SubscStoreApiCallLoggerTest < ActiveSupport::TestCase
  test "redact masks sensitive keys recursively" do
    payload = {
      "token_key" => "abc",
      "nested" => { "client_secret" => "secret", "ok" => 1 },
      "list" => [{ "cvc" => "123" }]
    }

    redacted = Api::V2::SubscStore::ApiCallLogger.redact(payload)

    assert_equal Api::V2::SubscStore::ApiCallLogger::REDACTED, redacted["token_key"]
    assert_equal Api::V2::SubscStore::ApiCallLogger::REDACTED, redacted["nested"]["client_secret"]
    assert_equal 1, redacted["nested"]["ok"]
    assert_equal Api::V2::SubscStore::ApiCallLogger::REDACTED, redacted["list"].first["cvc"]
  end
end
