require "test_helper"
require "ostruct"

class LexicaOfferResolverTest < ActiveSupport::TestCase
  def setup
    @scenario = OpenStruct.new(
      merchandise_id: "SAMPLE-SKU",
      landing_page_product_url: "https://lp.example.test/10ml",
      lexica_upsell_sku: "SAMPLE-UPSELL-SKU",
      lexica_upsell_product_url: "https://shop.example.test/30ml",
      lexica_cross_sell_sku: "SAMPLE-XSELL-SKU",
      lexica_cross_sell_product_url: "https://shop.example.test/xsell"
    )
  end

  def test_keeps_base_sku_when_upsell_declined
    resolved = resolve!(row("upsell", "not_upsell"))
    assert_equal "SAMPLE-SKU", resolved.sku
    assert_equal ["SAMPLE-SKU"], resolved.cart_skus
    assert_empty resolved.surfaces
    assert_equal false, resolved.click_confirm_teiki
  end

  def test_keeps_base_sku_and_flags_confirm_teiki_when_up1_selected
    resolved = resolve!(row("upsell", "up1"))
    assert_equal "SAMPLE-SKU", resolved.sku
    assert_equal "https://lp.example.test/10ml", resolved.product_url
    assert_equal ["SAMPLE-SKU"], resolved.cart_skus
    assert_includes resolved.surfaces, "chat_upsell"
    assert_equal true, resolved.click_confirm_teiki
  end

  def test_appends_cross_sell_when_xs1_selected
    resolved = resolve!(row("cross_sell", "xs1"))
    assert_equal ["SAMPLE-SKU", "SAMPLE-XSELL-SKU"], resolved.cart_skus
    assert_includes resolved.surfaces, "chat_cross_sell"
  end

  def test_up1_with_blank_upsell_sku_keeps_base_and_flags_teiki
    @scenario.lexica_upsell_sku = ""
    resolved = resolve!(row("upsell", "up1"))
    assert_equal "SAMPLE-SKU", resolved.sku
    assert_equal true, resolved.click_confirm_teiki
  end

  def test_raises_when_cross_sell_selected_and_sku_blank
    @scenario.lexica_cross_sell_sku = ""
    error = assert_raises(Api::V2::SeleniumServices::Lexica::OfferError) do
      resolve!(row("cross_sell", "xs1"))
    end
    assert_equal "missing_cross_sell_product", error.error_kind
  end

  def test_cross_sell_blank_url_falls_back_to_landing_page
    @scenario.lexica_cross_sell_product_url = ""
    resolved = resolve!(row("cross_sell", "xs1"))
    assert_equal "https://lp.example.test/10ml", resolved.cross_sell_url
    assert_includes resolved.cart_skus, "SAMPLE-XSELL-SKU"
  end

  private

  def row(name, value)
    OpenStruct.new(data_input_name: name, value: value)
  end

  def resolve!(*conversations)
    Api::V2::SeleniumServices::Lexica::OfferResolver.new(@scenario, conversations).resolve!
  end
end
