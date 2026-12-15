# frozen_string_literal: true

require "rails_helper"
require "ostruct"
require "json"

RSpec.describe "Api::V2::SeleniumServices::Lexica confirm teiki" do
  # LexicaStop lives in checkout.rb; touch Checkout so Zeitwerk loads it.
  before { Api::V2::SeleniumServices::Lexica::Checkout }

  class Harness
    include Api::V2::SeleniumServices::Lexica::CompleteOrder

    public :confirm_review_page

    attr_accessor :driver, :click_confirm_teiki, :confirm_teiki_applied, :offer_surfaces,
                  :scenario, :selenium_result, :sku, :log_tab_level
    attr_reader :clicks, :upsell_calls, :blocked_banner

    def initialize(urls:, blocked: nil, offer_flag: true)
      @urls = urls.dup
      @url_index = 0
      @blocked_banner = blocked
      @offer_flag = offer_flag
      @click_confirm_teiki = false
      @confirm_teiki_applied = false
      @offer_surfaces = []
      @sku = "_P046"
      @log_tab_level = 0
      @clicks = []
      @upsell_calls = 0
      @selenium_result = OpenStruct.new(resolved_sku: nil, offer_surfaces: nil)
      @driver = Object.new
      harness = self
      @driver.define_singleton_method(:current_url) { harness.current_url }
      @driver.define_singleton_method(:page_source) { "" }
    end

    def current_url
      @urls[[@url_index, @urls.length - 1].min].to_s
    end

    def advance_url!
      @url_index += 1 if @url_index < @urls.length - 1
    end

    def apply_confirm_upsell
      @upsell_calls += 1
      return unless @click_confirm_teiki

      unless @offer_flag
        raise Api::V2::SeleniumServices::Lexica::LexicaStop.new(
          "confirm_upsell_disabled",
          "チャットでアップセル選択済みですが confirm upsell が無効です"
        )
      end

      @confirm_teiki_applied = true
      @offer_surfaces |= ["confirm_upsell"]
      snapshot_confirm_teiki!
    end

    def snapshot_confirm_teiki!
      @selenium_result.resolved_sku = @sku.to_s
      @selenium_result.offer_surfaces = JSON.generate(Array(@offer_surfaces))
    end

    def purchase_blocked_banner
      @blocked_banner
    end

    def submit_button_by_text
      "button.btn-submit-checkout"
    end

    def click(selector, label, **_opts)
      @clicks << [selector, label]
      advance_url! if label.to_s == "confirm order"
    end

    def thanks_page?(url, _source)
      url.to_s.include?("/order/complete")
    end
  end

  it "entry then confirm applies teiki before final submit" do
    harness = Harness.new(
      urls: [
        "https://cart.example.test/order/entry",
        "https://cart.example.test/order/confirm",
        "https://cart.example.test/order/complete?code=1"
      ]
    )
    harness.click_confirm_teiki = true
    harness.confirm_review_page

    expect(harness.upsell_calls).to eq(1)
    expect(harness.confirm_teiki_applied).to be(true)
    expect(harness.offer_surfaces).to include("confirm_upsell")
    expect(harness.clicks).to eq(
      [
        ["button.btn-submit-checkout", "confirm order"],
        ["button.btn-submit-checkout", "confirm order"]
      ]
    )
  end

  it "confirm with blocked banner still runs teiki first" do
    harness = Harness.new(
      urls: [
        "https://cart.example.test/order/confirm",
        "https://cart.example.test/order/complete?code=1"
      ],
      blocked: "配送条件を満たしていないため購入いただけません。"
    )
    harness.click_confirm_teiki = true

    expect {
      harness.confirm_review_page
    }.to raise_error(Api::V2::SeleniumServices::Lexica::LexicaStop) { |error|
      expect(error.error_kind).to eq("purchase_blocked")
    }
    expect(harness.upsell_calls).to eq(1)
    expect(harness.confirm_teiki_applied).to be(true)
    expect(harness.clicks).to be_empty
  end

  it "confirm already on confirm applies teiki once" do
    harness = Harness.new(
      urls: [
        "https://cart.example.test/order/confirm",
        "https://cart.example.test/order/complete?code=1"
      ]
    )
    harness.click_confirm_teiki = true
    harness.confirm_review_page

    expect(harness.upsell_calls).to eq(1)
    expect(harness.clicks).to eq([["button.btn-submit-checkout", "confirm order"]])
    expect(harness.selenium_result.resolved_sku).to eq("_P046")
    expect(JSON.parse(harness.selenium_result.offer_surfaces)).to include("confirm_upsell")
  end

  it "raises disabled when teiki flag is off" do
    harness = Harness.new(
      urls: ["https://cart.example.test/order/confirm"],
      offer_flag: false
    )
    harness.click_confirm_teiki = true

    expect {
      harness.confirm_review_page
    }.to raise_error(Api::V2::SeleniumServices::Lexica::LexicaStop) { |error|
      expect(error.error_kind).to eq("confirm_upsell_disabled")
    }
    expect(harness.clicks).to be_empty
  end

  it "skips teiki when upsell not selected" do
    harness = Harness.new(
      urls: [
        "https://cart.example.test/order/confirm",
        "https://cart.example.test/order/complete?code=1"
      ]
    )
    harness.click_confirm_teiki = false
    harness.confirm_review_page

    expect(harness.upsell_calls).to eq(1)
    expect(harness.confirm_teiki_applied).to be(false)
    expect(harness.clicks).to eq([["button.btn-submit-checkout", "confirm order"]])
  end
end
