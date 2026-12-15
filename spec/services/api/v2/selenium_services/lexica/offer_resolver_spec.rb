# frozen_string_literal: true

require "rails_helper"
require "ostruct"

RSpec.describe Api::V2::SeleniumServices::Lexica::OfferResolver do
  let(:scenario) do
    OpenStruct.new(
      merchandise_id: "SAMPLE-SKU",
      landing_page_product_url: "https://lp.example.test/10ml",
      lexica_upsell_sku: "SAMPLE-UPSELL-SKU",
      lexica_upsell_product_url: "https://shop.example.test/30ml",
      lexica_cross_sell_sku: "SAMPLE-XSELL-SKU",
      lexica_cross_sell_product_url: "https://shop.example.test/xsell"
    )
  end

  def row(name, value)
    OpenStruct.new(data_input_name: name, value: value)
  end

  def resolve!(*conversations)
    described_class.new(scenario, conversations).resolve!
  end

  it "keeps base sku when upsell declined" do
    resolved = resolve!(row("upsell", "not_upsell"))
    expect(resolved.sku).to eq("SAMPLE-SKU")
    expect(resolved.cart_skus).to eq(["SAMPLE-SKU"])
    expect(resolved.surfaces).to be_empty
    expect(resolved.click_confirm_teiki).to be(false)
  end

  it "keeps base sku and flags confirm teiki when up1 selected" do
    resolved = resolve!(row("upsell", "up1"))
    expect(resolved.sku).to eq("SAMPLE-SKU")
    expect(resolved.product_url).to eq("https://lp.example.test/10ml")
    expect(resolved.cart_skus).to eq(["SAMPLE-SKU"])
    expect(resolved.surfaces).to include("chat_upsell")
    expect(resolved.click_confirm_teiki).to be(true)
  end

  it "appends cross sell when xs1 selected" do
    resolved = resolve!(row("cross_sell", "xs1"))
    expect(resolved.cart_skus).to eq(["SAMPLE-SKU", "SAMPLE-XSELL-SKU"])
    expect(resolved.surfaces).to include("chat_cross_sell")
  end

  it "keeps base and flags teiki when up1 selected with blank upsell sku" do
    scenario.lexica_upsell_sku = ""
    resolved = resolve!(row("upsell", "up1"))
    expect(resolved.sku).to eq("SAMPLE-SKU")
    expect(resolved.click_confirm_teiki).to be(true)
  end

  it "raises when cross sell selected and sku blank" do
    scenario.lexica_cross_sell_sku = ""
    expect {
      resolve!(row("cross_sell", "xs1"))
    }.to raise_error(Api::V2::SeleniumServices::Lexica::OfferError) { |error|
      expect(error.error_kind).to eq("missing_cross_sell_product")
    }
  end

  it "falls back cross sell blank url to landing page" do
    scenario.lexica_cross_sell_product_url = ""
    resolved = resolve!(row("cross_sell", "xs1"))
    expect(resolved.cross_sell_url).to eq("https://lp.example.test/10ml")
    expect(resolved.cart_skus).to include("SAMPLE-XSELL-SKU")
  end
end
