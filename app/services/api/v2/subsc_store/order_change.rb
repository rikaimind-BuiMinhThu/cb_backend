module Api
  module V2
    module SubscStore
  class OrderChange
    AFTER_ITEM_KEYS = %i[
      item_kind
      product_name
      merchandise_id
      variant_id
      course_id
      frequency_id
    ].freeze

    OFFER_KIND_UPSELL = "upsell"
    OFFER_KIND_CROSS_SELL = "cross_sell"
    OFFER_KINDS = [OFFER_KIND_UPSELL, OFFER_KIND_CROSS_SELL].freeze
    OFFER_MATCH_KEYS = %i[item_kind merchandise_id variant_id course_id frequency_id].freeze

    def initialize(credentials_source)
      @http = HttpClient.new(Credentials.from(credentials_source))
      @payment_config = PaymentConfig.new(@http)
    end

    def confirm_and_execute(order_id, payload)
      path = "/orders/#{order_id}/change_order_items"
      confirm = @http.put(path, payload)
      result = @http.post(path, payload)
      { confirm: confirm, result: result }
    end

    def build_payload(scenario, quantity: 1, after_item: nil, offer_kind: OFFER_KIND_UPSELL)
      config = scenario.subsc_store_config.with_indifferent_access
      after = normalize_after_item(after_item)
      kind = require_offer_kind!(offer_kind)
      ensure_after_item_allowed!(scenario, after) if after.present?

      before_kind = (config[:item_kind].presence || "products").to_s
      after_source = resolve_after_source(config, after)
      after_kind = after_source[:kind]
      frequency_id = after_source[:frequency_id]

      before_item = item_hash(
        before_kind,
        merchandise_id: config[:merchandise_id] || scenario.merchandise_id,
        variant_id: config[:variant_id],
        course_id: config[:course_id],
        quantity: quantity
      )
      selected_item = item_hash(
        after_kind,
        merchandise_id: after_source[:merchandise_id],
        variant_id: after_source[:variant_id],
        course_id: after_source[:course_id],
        quantity: quantity
      )

      after_item_payload = if kind == OFFER_KIND_CROSS_SELL
        raise Error, "Cross-sell item_kind must match the original item" if after_kind != before_kind

        merge_item_hashes(before_kind, before_item, selected_item)
      else
        selected_item
      end

      {
        order: {
          payment_method_shop_id: int_or_nil(
            @payment_config.credit_payment_method_shop_id || @payment_config.np_payment_method_shop_id
          ),
          frequency_id: int_or_nil(frequency_id),
          before_item: before_item,
          after_item: after_item_payload
        }.compact
      }
    end

    def self.allowed_after_items_from_scenario(scenario)
      conversation = parse_conversation(scenario)
      messages = conversation["messages"] || conversation[:messages] || []
      options = []

      Array(messages).each do |message|
        Array(message["message_content"] || message[:message_content]).each do |content|
          radio = content["radio_button"] || content[:radio_button]
          next unless radio.is_a?(Hash)

          Array(radio["upsell_button"] || radio[:upsell_button]).each do |option|
            next unless option.is_a?(Hash)

            offer_kind = (option["offer_kind"] || option[:offer_kind]).to_s
            next unless OFFER_KINDS.include?(offer_kind)

            subsc = option["subsc_store"] || option[:subsc_store]
            next unless subsc.is_a?(Hash)

            options << subsc.with_indifferent_access.slice(*AFTER_ITEM_KEYS.map(&:to_s), *AFTER_ITEM_KEYS)
          end
        end
      end

      options
    end

    def self.parse_conversation(scenario)
      raw = scenario.respond_to?(:conversation) ? scenario.conversation : nil
      return {} if raw.blank?
      return raw.with_indifferent_access if raw.is_a?(Hash)

      JSON.parse(raw.to_s)
    rescue JSON::ParserError
      {}
    end

    private

    def require_offer_kind!(offer_kind)
      kind = offer_kind.to_s.presence || OFFER_KIND_UPSELL
      return kind if OFFER_KINDS.include?(kind)

      raise Error, "offer_kind must be upsell or cross_sell"
    end

    def normalize_after_item(after_item)
      return nil if after_item.blank?

      if after_item.respond_to?(:permit)
        return after_item.permit(*AFTER_ITEM_KEYS).to_h.with_indifferent_access
      end

      after_item.to_h.with_indifferent_access.slice(*AFTER_ITEM_KEYS.map(&:to_s), *AFTER_ITEM_KEYS)
    end

    def ensure_after_item_allowed!(scenario, after)
      allowed = self.class.allowed_after_items_from_scenario(scenario)
      return if allowed.empty?
      return if allowed.any? { |candidate| after_item_matches?(candidate, after) }

      raise Error, "after_item is not an allowed offer option for this scenario"
    end

    def after_item_matches?(allowed, after)
      OFFER_MATCH_KEYS.all? do |key|
        left = allowed[key].to_s
        right = after[key].to_s
        left.blank? || left == right
      end
    end

    def resolve_after_source(config, after)
      if after.present?
        return {
          kind: (after[:item_kind].presence || "products").to_s,
          merchandise_id: after[:merchandise_id],
          variant_id: after[:variant_id],
          course_id: after[:course_id],
          frequency_id: after[:frequency_id].presence || config[:frequency_id]
        }
      end

      upsell = (config[:upsell] || {}).with_indifferent_access
      raise Error, "Upsell after_item is not configured" if upsell.blank?

      {
        kind: (upsell[:after_item_kind].presence || "regular_courses").to_s,
        merchandise_id: upsell[:after_merchandise_id],
        variant_id: upsell[:after_variant_id],
        course_id: upsell[:after_course_id],
        frequency_id: upsell[:after_frequency_id] || config[:frequency_id]
      }
    end

    def merge_item_hashes(kind, original_hash, added_hash)
      original = original_hash.with_indifferent_access
      added = added_hash.with_indifferent_access

      case kind.to_s
      when "regular_courses"
        {
          regular_courses: Array(original[:regular_courses]) + Array(added[:regular_courses])
        }
      when "distribution_courses"
        {
          distribution_courses: Array(original[:distribution_courses]) + Array(added[:distribution_courses])
        }
      else
        {
          products: Array(original[:products]) + Array(added[:products])
        }
      end
    end

    def item_hash(kind, merchandise_id:, variant_id:, course_id:, quantity:)
      case kind.to_s
      when "regular_courses"
        {
          regular_courses: [
            {
              id: int_or_nil(course_id),
              products: [{ id: int_or_nil(merchandise_id), variant_id: int_or_nil(variant_id), quantity: quantity }.compact]
            }.compact
          ]
        }
      when "distribution_courses"
        { distribution_courses: [{ id: int_or_nil(course_id) }] }
      else
        {
          products: [
            { id: int_or_nil(merchandise_id), variant_id: int_or_nil(variant_id), quantity: quantity }.compact
          ]
        }
      end
    end

    def int_or_nil(value)
      return nil if value.blank?

      value.to_i
    end
  end
end
  end
end
