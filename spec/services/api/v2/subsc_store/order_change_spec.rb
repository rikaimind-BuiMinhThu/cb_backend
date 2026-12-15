# frozen_string_literal: true

require "rails_helper"

RSpec.describe Api::V2::SubscStore::OrderChange do
  class FakePaymentConfig
    def credit_payment_method_shop_id
      11
    end

    def np_payment_method_shop_id
      nil
    end
  end

  class FakeScenario
    attr_reader :merchandise_id, :config, :conversation

    def initialize(config:, merchandise_id: nil, conversation: nil)
      @config = config.with_indifferent_access
      @merchandise_id = merchandise_id
      @conversation = conversation
    end

    def subsc_store_config
      @config
    end
  end

  let(:changer) do
    instance = described_class.allocate
    instance.instance_variable_set(:@payment_config, FakePaymentConfig.new)
    instance
  end

  it "upsell after_item replaces with selected product" do
    scenario = FakeScenario.new(
      config: {
        item_kind: "products",
        merchandise_id: "100",
        variant_id: "10",
        frequency_id: "5"
      }
    )
    after_item = {
      item_kind: "products",
      merchandise_id: "200",
      variant_id: "20",
      frequency_id: "5"
    }

    payload = changer.build_payload(
      scenario,
      quantity: 1,
      after_item: after_item,
      offer_kind: "upsell"
    )

    expect(payload.dig(:order, :before_item, :products)).to eq([{ id: 100, variant_id: 10, quantity: 1 }])
    expect(payload.dig(:order, :after_item, :products)).to eq([{ id: 200, variant_id: 20, quantity: 1 }])
  end

  it "cross_sell after_item appends selected product onto original" do
    scenario = FakeScenario.new(
      config: {
        item_kind: "products",
        merchandise_id: "100",
        variant_id: "10",
        frequency_id: "5"
      }
    )
    after_item = {
      item_kind: "products",
      merchandise_id: "200",
      variant_id: "20",
      frequency_id: "5"
    }

    payload = changer.build_payload(
      scenario,
      quantity: 2,
      after_item: after_item,
      offer_kind: "cross_sell"
    )

    products = payload.dig(:order, :after_item, :products).map(&:stringify_keys)
    expect(products).to eq(
      [
        { "id" => 100, "variant_id" => 10, "quantity" => 2 },
        { "id" => 200, "variant_id" => 20, "quantity" => 2 }
      ]
    )
  end

  it "raises when cross_sell item_kind differs" do
    scenario = FakeScenario.new(
      config: {
        item_kind: "products",
        merchandise_id: "100",
        variant_id: "10"
      }
    )
    after_item = {
      item_kind: "regular_courses",
      merchandise_id: "200",
      course_id: "9",
      variant_id: "20"
    }

    expect {
      changer.build_payload(
        scenario,
        after_item: after_item,
        offer_kind: "cross_sell"
      )
    }.to raise_error(Api::V2::SubscStore::Error, /item_kind/)
  end

  it "rejects unknown offer_kind" do
    scenario = FakeScenario.new(
      config: {
        item_kind: "products",
        merchandise_id: "100"
      }
    )

    expect {
      changer.build_payload(
        scenario,
        after_item: { item_kind: "products", merchandise_id: "200" },
        offer_kind: "keep"
      )
    }.to raise_error(Api::V2::SubscStore::Error, /offer_kind/)
  end

  it "rejects after_item not listed in scenario offer options" do
    scenario = FakeScenario.new(
      config: {
        item_kind: "products",
        merchandise_id: "100"
      },
      conversation: {
        "messages" => [
          {
            "message_content" => [
              {
                "type" => "radio_button",
                "radio_button" => {
                  "upsell_button" => [
                    {
                      "offer_kind" => "upsell",
                      "subsc_store" => {
                        "item_kind" => "products",
                        "merchandise_id" => "200",
                        "variant_id" => "20"
                      }
                    }
                  ]
                }
              }
            ]
          }
        ]
      }
    )

    expect {
      changer.build_payload(
        scenario,
        after_item: {
          item_kind: "products",
          merchandise_id: "999",
          variant_id: "1"
        },
        offer_kind: "upsell"
      )
    }.to raise_error(Api::V2::SubscStore::Error, /after_item/)
  end
end
