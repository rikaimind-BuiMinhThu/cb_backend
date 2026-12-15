require "rails_helper"

RSpec.describe Api::V2::SubscStore::ResolveCredentials do
  describe ".call" do
    it "returns credentials without a code key when client is blank" do
      credentials_class = Class.new do
        attr_reader :shop_url, :client_id, :client_secret
        def initialize(shop_url:, client_id:, client_secret:)
          @shop_url = shop_url
          @client_id = client_id
          @client_secret = client_secret
        end
        def complete?; false; end
      end
      stub_const("Api::V2::SubscStore::Credentials", credentials_class)

      result = described_class.call(params: { shop_url: "https://x.example" }, client: nil)

      expect(result).to be_a(credentials_class)
      expect(result.shop_url).to eq("https://x.example")
    end
  end
end
