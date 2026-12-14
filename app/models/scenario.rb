class Scenario < ApplicationRecord
  include ScenarioExtraConfig
  include ScenarioExecutionPolicy

  belongs_to :chatbot
  belongs_to :subsc_store_api_configuration, optional: true
  has_many :analytic_scenarios, dependent: :destroy
  has_many :scenario_pages, dependent: :destroy
  has_many :scenario_user_responses
  has_many :scenario_user_response_messages, dependent: :destroy
  has_one :tamago_repeat_config

  validates :name, presence: true, uniqueness: { scope: :chatbot }
  validates :scenario_type, inclusion: { in: %w[payment faq] }, allow_nil: false

  def shopify_payment_merchandise_context?
    uid = chatbot&.user_id
    return false unless uid
    return false unless (scenario_type.presence || "payment").to_s == "payment"
    Client.get_cart_system_by_user_id(uid).to_s == "shopify"
  end

  def merchandise_id_for_api
    return nil unless shopify_payment_merchandise_context?
    merchandise_id
  end

  def product_id_cross_sell_for_api
    return nil unless shopify_payment_merchandise_context?
    return nil unless is_used_crosssell
    product_id_cross_sell
  end

  def owning_client
    chatbot&.user&.client
  end

  def requires_subsc_store_api_configuration?
    client = owning_client
    return false unless client&.subsc_store?

    execution_policy_api?
  end

  def scenario_subsc_store_config
    hash = extra_config_hash
    (hash["subsc_store"] || hash[:subsc_store] || {}).with_indifferent_access
  end

  def subsc_store_product_config_complete?
    return true unless requires_subsc_store_api_configuration?

    cfg = scenario_subsc_store_config
    item_kind = (cfg["item_kind"].presence || cfg[:item_kind].presence || "products").to_s
    merch_id = cfg["merchandise_id"].presence || cfg[:merchandise_id].presence || merchandise_id
    course_id = cfg["course_id"].presence || cfg[:course_id].presence

    return merch_id.present? if item_kind == "products"

    course_id.present?
  end
end
