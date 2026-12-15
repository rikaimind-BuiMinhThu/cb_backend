# frozen_string_literal: true

require "rails_helper"

RSpec.describe Api::V2::Lexica::UrlSafety do
  it "allows https mirai cart and shop hosts" do
    expect(described_class.allowed?("https://cart.mirai-japan.co.jp/")).to be(true)
    expect(described_class.allowed?("https://mirai-japan.co.jp/path")).to be(true)
    expect(described_class.allowed?("https://lp.mirai-japan.co.jp/ab/x")).to be(true)
  end

  it "rejects http, private, and foreign hosts" do
    expect(described_class.allowed?("http://cart.mirai-japan.co.jp/")).to be(false)
    expect(described_class.allowed?("https://169.254.169.254/latest/meta-data")).to be(false)
    expect(described_class.allowed?("https://evil.example/")).to be(false)
    expect(described_class.allowed?("javascript:alert(1)")).to be(false)
  end

  it "raises for unsafe urls via assert_allowed!" do
    expect {
      described_class.assert_allowed!("https://evil.example/", field: :lexica_cart_url)
    }.to raise_error(ArgumentError)
  end
end
