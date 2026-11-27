require "test_helper"
require_relative "../../app/services/subsc_store/error"
require_relative "../../app/services/subsc_store/order_change"

class SubscStoreOrderChangeTest < ActiveSupport::TestCase
  class FakePaymentConfig
    def credit_payment_method_shop_id
      11
    end

    def np_payment_method_shop_id
      nil
    end
  end

  class FakeScenario
    attr_reader :merchandise_id, :config

    def initialize(config:, merchandise_id: nil)
      @config = config.with_indifferent_access
      @merchandise_id = merchandise_id
    end

    def subsc_store_config
      @config
    end
  end

  setup do
    @changer = SubscStore::OrderChange.allocate
    @changer.instance_variable_set(:@payment_config, FakePaymentConfig.new)
  end

  test "upsell after_item replaces with selected product" do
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

    payload = @changer.build_payload(
      scenario,
      quantity: 1,
      after_item: after_item,
      offer_kind: "upsell"
    )

    assert_equal [{ id: 100, variant_id: 10, quantity: 1 }], payload.dig(:order, :before_item, :products)
    assert_equal [{ id: 200, variant_id: 20, quantity: 1 }], payload.dig(:order, :after_item, :products)
  end

  test "cross_sell after_item appends selected product onto original" do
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

    payload = @changer.build_payload(
      scenario,
      quantity: 2,
      after_item: after_item,
      offer_kind: "cross_sell"
    )

    products = payload.dig(:order, :after_item, :products).map(&:stringify_keys)
    assert_equal(
      [
        { "id" => 100, "variant_id" => 10, "quantity" => 2 },
        { "id" => 200, "variant_id" => 20, "quantity" => 2 }
      ],
      products
    )
  end

  test "cross_sell raises when item_kind differs" do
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

    error = assert_raises(SubscStore::Error) do
      @changer.build_payload(
        scenario,
        after_item: after_item,
        offer_kind: "cross_sell"
      )
    end
    assert_match(/item_kind/, error.message)
  end
end
