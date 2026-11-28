class SubscStoreApiLog < ApplicationRecord
  API_ACTIONS = %w[confirm_order create_order change_order_items].freeze
  OFFER_KINDS = %w[base upsell cross_sell].freeze

  belongs_to :client
  belongs_to :chatbot
  belongs_to :scenario

  validates :user_input_id, presence: true
  validates :api_action, inclusion: { in: API_ACTIONS }
  validates :offer_kind, inclusion: { in: OFFER_KINDS }

  scope :for_chatbot, ->(chatbot_id) { where(chatbot_id: chatbot_id) }
  scope :newest_first, -> { order(created_at: :desc) }

  def request_json
    parse_json(request_body)
  end

  def response_json
    parse_json(response_body)
  end

  private

  def parse_json(raw)
    return nil if raw.blank?

    JSON.parse(raw)
  rescue JSON::ParserError
    raw
  end
end
