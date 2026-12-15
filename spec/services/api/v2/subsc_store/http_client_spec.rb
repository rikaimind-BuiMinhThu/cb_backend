# frozen_string_literal: true

require "rails_helper"

RSpec.describe Api::V2::SubscStore::HttpClient do
  describe ".api_base_url" do
    it "keeps http for loopback with port" do
      expect(described_class.api_base_url("http://127.0.0.1:4010")).to eq("http://127.0.0.1:4010/api/v1")
      expect(described_class.api_base_url("http://localhost:4010")).to eq("http://localhost:4010/api/v1")
    end

    it "keeps http for Docker Desktop host gateway" do
      expect(described_class.api_base_url("http://host.docker.internal:4010")).to eq(
        "http://host.docker.internal:4010/api/v1"
      )
    end

    it "uses https for remote hosts" do
      expect(described_class.api_base_url("shop.example.com")).to eq("https://shop.example.com/api/v1")
      expect(described_class.api_base_url("https://shop.example.com")).to eq("https://shop.example.com/api/v1")
      expect(described_class.api_base_url("http://shop.example.com")).to eq("https://shop.example.com/api/v1")
    end

    it "allows bare loopback host as http" do
      expect(described_class.api_base_url("127.0.0.1:4010")).to eq("http://127.0.0.1:4010/api/v1")
      expect(described_class.api_base_url("localhost:4010")).to eq("http://localhost:4010/api/v1")
    end
  end
end
