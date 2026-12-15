require "json"

module Api
  module V2
    module SubscStore
  class ApiCallLogger
    REDACTED = "[REDACTED]".freeze
    SENSITIVE_KEYS = %w[
      number
      card_number
      masked_card_number
      cvc
      cvv
      security_code
      token
      token_key
      access_token
      client_secret
      password
      pan
    ].freeze

    def self.record!(
      client:,
      scenario:,
      user_input_id:,
      api_action:,
      offer_kind:,
      http_method:,
      path:,
      request_body:,
      response_body:,
      success:,
      http_status: nil,
      error_message: nil
    )
      chatbot = scenario&.chatbot
      return if client.blank? || scenario.blank? || chatbot.blank? || user_input_id.blank?

      SubscStoreApiLog.create!(
        client_id: client.id,
        chatbot_id: chatbot.id,
        scenario_id: scenario.id,
        user_input_id: user_input_id.to_s,
        api_action: api_action.to_s,
        offer_kind: normalize_offer_kind(offer_kind),
        http_method: http_method.to_s.presence,
        path: path.to_s.presence,
        request_body: dump_json(redact(request_body)),
        response_body: dump_json(redact(response_body)),
        http_status: http_status,
        success: !!success,
        error_message: error_message.to_s.presence,
        used_mock: client.respond_to?(:use_subsc_store_mock?) && !!client.use_subsc_store_mock?
      )
    rescue StandardError => e
      Rails.logger.error("[::Api::V2::SubscStore::ApiCallLogger] #{e.class}: #{e.message}")
      nil
    end

    def self.normalize_offer_kind(offer_kind)
      kind = offer_kind.to_s
      return "cross_sell" if kind == "cross_sell"
      return "upsell" if kind == "upsell"

      "base"
    end

    def self.dump_json(value)
      return nil if value.nil?
      return value if value.is_a?(String)

      JSON.generate(value)
    rescue StandardError
      value.to_s
    end

    def self.redact(value)
      case value
      when Hash
        value.each_with_object({}) do |(key, child), memo|
          key_s = key.to_s
          memo[key] = if SENSITIVE_KEYS.include?(key_s)
            REDACTED
          else
            redact(child)
          end
        end
      when Array
        value.map { |item| redact(item) }
      else
        value
      end
    end
  end
end
  end
end
