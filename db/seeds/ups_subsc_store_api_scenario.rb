# frozen_string_literal: true

# Rebuild ups@local.test chatbot scenario for SubscStore policy=API against the local mock.
#
# Conversation shape:
#   ... form fields...
#   → pre-create upsell/cross-sell offer
#   → confirm message (API confirm)
#   → create-order submit
#   → post-create upsell/cross-sell offer
#
#   docker compose exec app bundle exec rails runner db/seeds/ups_subsc_store_api_scenario.rb

require "base64"
require Rails.root.join("db/seeds/templates/catalog.rb").to_s
require Rails.root.join("db/seeds/templates/conversation_builder.rb").to_s

OWNER_EMAIL = ENV.fetch("UPS_OWNER_EMAIL", "ups@local.test")
SCENARIO_NAME = ENV.fetch("UPS_SCENARIO_NAME", "テスト")
MOCK_SHOP_URL = ENV.fetch("UPS_MOCK_SHOP_URL", "http://host.docker.internal:4010")
MOCK_CLIENT_ID = ENV.fetch("UPS_MOCK_CLIENT_ID", "mock-client")
MOCK_CLIENT_SECRET = ENV.fetch("UPS_MOCK_CLIENT_SECRET", "mock-secret")
LP_URL = ENV.fetch("UPS_LP_URL", "http://localhost:3001/preview")

PRE_ORDER_SAVE = "pre_order_offer"
POST_ORDER_SAVE = "post_order_offer"
KEEP_VALUE = "そのまま注文する"
UPSELL_VALUE = "アップセルする"
CROSS_SELL_VALUE = "クロスセルする"

def cond_is(name, value)
  [{
    "linkCondition" => "and",
    "condition" => "is",
    "nameCondition" => name,
    "inputCondition" => value
  }]
end

def svg_img(label)
  # Base64 avoids CGI.escape "+" (invalid in data:image/svg+xml URIs).
  svg = <<~SVG.gsub(/\s+/, " ").strip
    <svg xmlns="http://www.w3.org/2000/svg" width="320" height="80">
      <rect width="100%" height="100%" fill="#f5f5f5" stroke="#dddddd" stroke-width="1"/>
      <text x="50%" y="50%" dominant-baseline="middle" text-anchor="middle"
        font-size="16" font-family="sans-serif" fill="#333333">#{label}</text>
    </svg>
  SVG
  "data:image/svg+xml;base64,#{Base64.strict_encode64(svg)}"
end

def offer_option(id:, value:, offer_kind:, subsc_store: nil)
  image = svg_img(value)
  option = {
    "id" => id,
    "value" => value,
    "offer_kind" => offer_kind,
    "img" => image,
    "design" => {
      "common" => { "padding" => 8, "border_width" => 1 },
      "normal" => { "background_color" => "#FFFFFF", "image" => image },
      "selected" => { "background_color" => "#E8F1FF", "image" => image },
      "unselected" => { "background_color" => "#FFFFFF", "image" => image }
    }
  }
  option["subsc_store"] = subsc_store if subsc_store
  option
end

def offer_options
  [
    offer_option(
      id: 1,
      value: UPSELL_VALUE,
      offer_kind: "upsell",
      subsc_store: {
        "item_kind" => "regular_courses",
        "product_name" => "化粧水定期コース",
        "merchandise_id" => "101",
        "variant_id" => "1001",
        "course_id" => "201",
        "frequency_id" => "1"
      }
    ),
    offer_option(
      id: 2,
      value: KEEP_VALUE,
      offer_kind: "keep"
    ),
    offer_option(
      id: 3,
      value: CROSS_SELL_VALUE,
      offer_kind: "cross_sell",
      subsc_store: {
        "item_kind" => "products",
        "product_name" => "サンプル美容液",
        "merchandise_id" => "102",
        "variant_id" => "1003",
        "course_id" => "",
        "frequency_id" => ""
      }
    )
  ]
end

def bot_text(id, content, conditions: [])
  {
    "id" => id,
    "hidden" => false,
    "belong_to" => "bot",
    "conditions" => conditions,
    "is_display_button_next" => true,
    "message_content" => [
      {
        "id" => 1,
        "type" => "text_input",
        "text_input" => {
          "content" => content,
          "use_for_confirm_message" => false
        }
      }
    ]
  }
end

def upsell_offer_message(id, save_name, conditions: [])
  {
    "id" => id,
    "hidden" => false,
    "belong_to" => "user",
    "conditions" => conditions,
    "is_display_button_next" => true,
    "message_content" => [
      {
        "id" => 1,
        "type" => "radio_button",
        "data_input_name" => save_name,
        "radio_button" => {
          "title_require" => true,
          "title" => "ご提案",
          "require" => true,
          "type" => "upsell_button",
          # Empty until the user picks — preview selection key is option `value`.
          "initial_selection" => "",
          "is_save_input_content" => true,
          "save_input_content" => save_name,
          "img_layout" => { "type" => "vertical", "custom_widths" => ["100"] },
          "option_padding" => "0px",
          "option_margin" => "5px",
          "default" => [{ "id" => 1 }],
          "upsell_button" => offer_options,
          "radio_button_img" => [{ "id" => 1 }],
          "block_style" => [{ "id" => 1 }]
        }
      }
    ]
  }
end

def confirm_message(id, conditions: [])
  fields = %w[
    customer_name customer_name_kana email tel zip_code address product quantity
    payment_method card item_total tax_total shipping_fee payment_fee total
  ].map { |key| { "key" => key, "visible" => true } }

  {
    "id" => id,
    "hidden" => false,
    "belong_to" => "bot",
    "conditions" => conditions,
    "is_display_button_next" => true,
    "message_content" => [
      {
        "id" => 1,
        "type" => "text_input",
        "text_input" => {
          "content" => "ご注文内容を確認しています…",
          "use_for_confirm_message" => true,
          "confirm_display_fields" => fields
        }
      }
    ]
  }
end

def create_order_message(id, conditions: [])
  {
    "id" => id,
    "hidden" => false,
    "belong_to" => "user",
    "conditions" => conditions,
    "is_display_button_next" => false,
    "message_content" => [
      {
        "id" => 1,
        "type" => "agree_term",
        "agree_term" => {
          "require" => true,
          "title_require" => true,
          "title" => "利用規約",
          "term" => "本サービス利用規約に同意します。",
          "type" => "detail_content",
          "detail_content" => { "content" => "シード用の利用規約です。" },
          "post_link_only" => [{}]
        }
      },
      {
        "id" => 2,
        "type" => "button_submit",
        "button_submit_name" => "注文を確定する",
        "button_submit" => {
          "title_require" => false,
          "require" => false,
          "is_display_error_message" => false,
          "is_use_js" => false,
          "is_used_cart_confirm_page" => false,
          "use_for_confirm_order" => true,
          "button_image_url" => "",
          "button_image_width" => "50%"
        }
      }
    ]
  }
end

def attach_credit_conditions!(messages)
  messages.each do |message|
    contents = Array(message["message_content"])
    is_card = contents.any? { |c| c["type"] == "card_payment_radio_button" }
    is_card_prompt = contents.any? do |c|
      c["type"] == "text_input" && c.dig("text_input", "content").to_s.include?("カード情報")
    end
    next unless is_card || is_card_prompt

    message["conditions"] = cond_is("payment_method", "credit_card")
  end
end

def strip_template_tail!(messages)
  messages.reject! do |message|
    contents = Array(message["message_content"])
    contents.any? { |c| %w[order_confirm agree_term].include?(c["type"]) } ||
      contents.any? { |c| c.dig("text_input", "content").to_s.include?("利用規約") }
  end
end

def resequence!(messages)
  messages.each_with_index { |message, index| message["id"] = index + 1 }
end

owner = User.find_by!(email: OWNER_EMAIL)
client = owner.client
raise "client missing for #{OWNER_EMAIL}" if client.blank?
raise "client cart_system must be subsc_store (got #{client.cart_system})" unless client.subsc_store?

chatbot = Chatbot.joins(:user).where(users: { client_id: client.id }).order(:id).first
chatbot ||= Chatbot.where(user_id: User.where(client_id: client.id).select(:id)).order(:id).first
raise "no chatbot for client #{client.id}" if chatbot.blank?

api_config = client.subsc_store_api_configurations.find_by(shop_url: MOCK_SHOP_URL)
api_config ||= client.subsc_store_api_configurations.find_by(name: "Local Mock API")
api_config ||= client.subsc_store_api_configurations.order(:id).last
api_config ||= client.subsc_store_api_configurations.build(name: "Local Mock API")
api_config.name = api_config.name.presence || "Local Mock API"
api_config.shop_url = MOCK_SHOP_URL
api_config.api_client_id = MOCK_CLIENT_ID
api_config.api_client_secret = MOCK_CLIENT_SECRET
api_config.save!
api_config.refresh_catalog!

row = Seeds::Templates::Catalog.scenario_rows.find { |item| item[:cart] == :subsc_store && item[:amazon_pay] == false }
raise "SubscStore AmazonPay非対応 template row missing" if row.blank?

order_confirm = Seeds::Templates::Catalog.order_confirm_rows
  .find { |item| item[:key] == :subsc_store }
  .fetch(:config)
base = Seeds::Templates::ConversationBuilder.new.build(row, order_confirm_config: order_confirm)
messages = Array(base["messages"]).map(&:deep_stringify_keys)

strip_template_tail!(messages)
attach_credit_conditions!(messages)

next_id = messages.map { |m| m["id"].to_i }.max.to_i + 1

# --- BEFORE create_order: upsell / cross-sell / keep ---
messages << bot_text(next_id, "ご注文前にコース変更・追加はいかがですか？")
next_id += 1
messages << upsell_offer_message(next_id, PRE_ORDER_SAVE)
next_id += 1

# Confirm + create (always shown; empty 条件)
messages << bot_text(next_id, "ご注文内容をご確認ください。")
next_id += 1
messages << confirm_message(next_id)
next_id += 1
messages << create_order_message(next_id)
next_id += 1

# --- AFTER create_order: upsell / cross-sell / keep ---
# Always show (empty 条件). change_order_items runs only for this block
# because Preview skips API calls until after use_for_confirm_order.
messages << bot_text(next_id, "ご注文ありがとうございます。さらに追加のご提案はいかがですか？")
next_id += 1
messages << upsell_offer_message(next_id, POST_ORDER_SAVE)
next_id += 1
messages << bot_text(next_id, "お申し込みが完了しました。ありがとうございました。")

resequence!(messages)
conversation = base.merge("messages" => messages)

extra = row[:extra_config].deep_stringify_keys
extra["subsc_store"] = {
  "item_kind" => "products",
  "product_name" => "サンプル化粧水",
  "merchandise_id" => "101",
  "variant_id" => "1001",
  "course_id" => "",
  "frequency_id" => "1",
  "upsell" => {
    "enabled" => true,
    "after_item_kind" => "regular_courses",
    "after_merchandise_id" => "101",
    "after_variant_id" => "1001",
    "after_course_id" => "201",
    "after_frequency_id" => "1"
  }
}

scenario = Scenario.find_or_initialize_by(chatbot: chatbot, name: SCENARIO_NAME)
scenario.assign_attributes(
  scenario_type: "payment",
  conversation: JSON.generate(conversation),
  extra_config: JSON.generate(extra),
  execution_policy: :api,
  subsc_store_api_configuration_id: api_config.id,
  landing_page_product_url: LP_URL,
  is_use_only_regular_order: false,
  is_used_crosssell: true,
  merchandise_id: nil,
  # Also show thanks HTML on post-offer 次へ (in addition to trailing bot copy).
  is_used_thanks_message: true,
  thanks_message_html: "お申し込みが完了しました。ありがとうございました。"
)
scenario.sync_fukushashiki_from_execution_policy!
scenario.save!

chatbot.update!(scenario_selected: scenario.id)

ScenarioPage.find_or_create_by!(scenario: scenario, url: LP_URL) do |page|
  page.num_type = :num_of_start
end
ScenarioPage.find_or_create_by!(scenario: scenario, url: "#{LP_URL}/thanks") do |page|
  page.num_type = :num_of_cv
end

puts "Updated SubscStore API test scenario"
puts "  owner:     #{OWNER_EMAIL}"
puts "  client:    #{client.id} #{client.name}"
puts "  chatbot:   #{chatbot.id} #{chatbot.bot_name}"
puts "  scenario:  #{scenario.id} #{scenario.name}"
puts "  policy:    #{scenario.execution_policy}"
puts "  api_cfg:   #{api_config.id} #{api_config.shop_url}"
puts "  messages:  #{messages.size}"
messages.each_with_index do |message, index|
  types = Array(message["message_content"]).map { |c| c["type"] }
  cond = message["conditions"]
  puts "  #{index + 1}. belong=#{message['belong_to']} types=#{types} cond=#{cond.inspect}"
end
