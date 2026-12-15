# frozen_string_literal: true

require "rails_helper"
require "ostruct"

RSpec.describe Api::V2::SubscStore::Credentials do
  it "from configuration uses api_client fields" do
    source = OpenStruct.new(
      shop_url: "shop.example.com",
      api_client_id: "cid",
      api_client_secret: "secret"
    )

    credentials = described_class.from(source)

    expect(credentials.shop_url).to eq("shop.example.com")
    expect(credentials.client_id).to eq("cid")
    expect(credentials.client_secret).to eq("secret")
    expect(credentials.complete?).to be(true)
  end

  it "from client-like object uses client_id fields" do
    source = OpenStruct.new(
      shop_url: "shop.example.com",
      client_id: "legacy-cid",
      client_secret: "legacy-secret"
    )

    credentials = described_class.from(source)

    expect(credentials.client_id).to eq("legacy-cid")
    expect(credentials.client_secret).to eq("legacy-secret")
  end

  it "is incomplete when fields are blank" do
    credentials = described_class.new(
      shop_url: "",
      client_id: "cid",
      client_secret: "secret"
    )

    expect(credentials.complete?).to be(false)
  end
end
