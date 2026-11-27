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

    def build_payload(scenario, quantity: 1, after_item: nil)
      config = scenario.subsc_store_config.with_indifferent_access
      after = normalize_after_item(after_item)

      before_kind = (config[:item_kind].presence || "products").to_s
      after_source = resolve_after_source(config, after)
      after_kind = after_source[:kind]
      frequency_id = after_source[:frequency_id]

      {
        order: {
          payment_method_shop_id: int_or_nil(
            @payment_config.credit_payment_method_shop_id || @payment_config.np_payment_method_shop_id
          ),
          frequency_id: int_or_nil(frequency_id),
          before_item: item_hash(
            before_kind,
            merchandise_id: config[:merchandise_id] || scenario.merchandise_id,
            variant_id: config[:variant_id],
            course_id: config[:course_id],
            quantity: quantity
          ),
          after_item: item_hash(
            after_kind,
            merchandise_id: after_source[:merchandise_id],
            variant_id: after_source[:variant_id],
            course_id: after_source[:course_id],
            quantity: quantity
          )
        }.compact
      }
    end

    private

    def normalize_after_item(after_item)
      return nil if after_item.blank?

      if after_item.respond_to?(:permit)
        return after_item.permit(*AFTER_ITEM_KEYS).to_h.with_indifferent_access
      end

      after_item.to_h.with_indifferent_access.slice(*AFTER_ITEM_KEYS.map(&:to_s), *AFTER_ITEM_KEYS)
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
