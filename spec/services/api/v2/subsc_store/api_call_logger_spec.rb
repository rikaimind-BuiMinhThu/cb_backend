# frozen_string_literal: true

require "rails_helper"

RSpec.describe Api::V2::SubscStore::ApiCallLogger do
  it "redacts sensitive keys recursively" do
    payload = {
      "token_key" => "abc",
      "nested" => { "client_secret" => "secret", "ok" => 1 },
      "list" => [{ "cvc" => "123" }]
    }

    redacted = described_class.redact(payload)

    expect(redacted["token_key"]).to eq(described_class::REDACTED)
    expect(redacted["nested"]["client_secret"]).to eq(described_class::REDACTED)
    expect(redacted["nested"]["ok"]).to eq(1)
    expect(redacted["list"].first["cvc"]).to eq(described_class::REDACTED)
  end
end
