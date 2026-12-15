# frozen_string_literal: true

require "rails_helper"
require "json"

RSpec.describe Api::V2::Captcha::TwoCaptcha do
  class FakeResponse
    attr_reader :body, :code

    def initialize(body, code: "200")
      @body = body
      @code = code
    end

    def is_a?(klass)
      return true if klass == Net::HTTPSuccess && code.to_i.between?(200, 299)

      super
    end
  end

  class TestClient < Api::V2::Captcha::TwoCaptcha
    attr_accessor :http_queue

    def initialize
      super(log_tab_level: 0)
      @http_queue = []
    end

    def api_key
      "test-api-key"
    end

    def sleep(*)
      nil
    end

    def http_get(uri)
      raise "unexpected HTTP call: #{uri}" if @http_queue.empty?

      @http_queue.shift.call(uri)
    end
  end

  let(:client) { TestClient.new }

  it "process_v3 returns token id and io payloads" do
    captured_in_query = nil
    client.http_queue = [
      lambda { |uri|
        captured_in_query = URI.decode_www_form(uri.query).to_h
        FakeResponse.new({ status: 1, request: "2122988149" }.to_json)
      },
      lambda { |_uri| FakeResponse.new({ status: 1, request: "CAPCHA_NOT_READY" }.to_json) },
      lambda { |_uri| FakeResponse.new({ status: 1, request: "03AHJ_token_sample_long_enough" }.to_json) },
    ]

    result = client.process_v3(
      sitekey: "6LfZil0UAAAAAAdm1Dpzsw9q0F11-bmervx9g5fE",
      page_url: "https://cart.mirai-japan.co.jp/order/signin",
      action: "verify",
      min_score: 0.3
    )

    expect(result[:token]).to eq("03AHJ_token_sample_long_enough")
    expect(result[:id]).to eq("2122988149")
    expect(captured_in_query["method"]).to eq("userrecaptcha")
    expect(captured_in_query["version"]).to eq("v3")
    expect(captured_in_query["googlekey"]).to eq("6LfZil0UAAAAAAdm1Dpzsw9q0F11-bmervx9g5fE")
    expect(captured_in_query["pageurl"]).to eq("https://cart.mirai-japan.co.jp/order/signin")
    expect(captured_in_query["action"]).to eq("verify")
    expect(captured_in_query["min_score"]).to eq("0.3")

    create_request = result[:create_request]
    expect(create_request["url"]).to eq(described_class::IN_URL)
    expect(create_request["parameters"]["method"]).to eq("userrecaptcha")
    expect(create_request["parameters"]["key"]).to be_nil
    expect(JSON.generate(create_request)).not_to include("test-api-key")
    expect(result[:create_response]["status"]).to eq(1)
    expect(result[:create_response]["request"]).to eq("2122988149")

    get_request = result[:get_request]
    expect(get_request["url"]).to eq(described_class::RES_URL)
    expect(get_request["parameters"]["action"]).to eq("get")
    expect(get_request["parameters"]["id"]).to eq("2122988149")
    expect(get_request["parameters"]["key"]).to be_nil
    expect(result[:get_response]["request"]).to eq(described_class::TOKEN_PLACEHOLDER)
  end

  it "report good returns request response without key" do
    captured = nil
    client.http_queue = [
      lambda { |uri|
        captured = URI.decode_www_form(uri.query).to_h
        FakeResponse.new({ status: 1, request: "OK_REPORT_RECORDED" }.to_json)
      },
    ]

    result = client.report("2122988149", good: true)

    expect(captured["action"]).to eq("reportgood")
    expect(captured["id"]).to eq("2122988149")
    expect(captured["key"]).to eq("test-api-key")
    expect(result[:request]["url"]).to eq(described_class::RES_URL)
    expect(result[:request]["parameters"]["action"]).to eq("reportgood")
    expect(result[:request]["parameters"]["key"]).to be_nil
    expect(JSON.generate(result[:request])).not_to include("test-api-key")
    expect(result[:response]["request"]).to eq("OK_REPORT_RECORDED")
  end

  it "report bad hits reportbad" do
    captured = nil
    client.http_queue = [
      lambda { |uri|
        captured = URI.decode_www_form(uri.query).to_h
        FakeResponse.new({ status: 1, request: "OK_REPORT_RECORDED" }.to_json)
      },
    ]

    result = client.report("2122988149", good: false)

    expect(captured["action"]).to eq("reportbad")
    expect(result[:request]["parameters"]["action"]).to eq("reportbad")
  end

  it "raises when sitekey blank" do
    expect {
      client.process_v3(sitekey: "", page_url: "https://example.com")
    }.to raise_error(RuntimeError, /sitekey/i)
  end
end
