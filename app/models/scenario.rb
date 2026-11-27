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
  validate :subsc_store_api_configuration_must_belong_to_client
  validate :subsc_store_api_configuration_required_for_api_only

  before_validation :assign_default_subsc_store_api_configuration, on: :create

  enum order_execution_mode: {
    fukushashiki_only: 1,
    api_only: 2,
    rpa: 3
  }, _prefix: :order_execution

  def owning_client
    chatbot&.user&.client
  end

  def requires_subsc_store_api_configuration?
    client = owning_client
    return false unless client&.subsc_store?
    # Create modal only sets a name — require config later in settings / runtime.
    return false if new_record? && order_execution_mode.blank?

    order_execution_api_only? || OrderExecutionMode.resolve(client, self) == :api_only
  end

  def subsc_store_api_ready?
    config = subsc_store_api_configuration
    config.present? && config.credentials_complete?
  end

  def subsc_store_api_credentials
    return nil unless subsc_store_api_ready?

    subsc_store_api_configuration.as_credentials
  end

  def scenario_subsc_store_config
    hash = extra_config_hash
    (hash["subsc_store"] || hash[:subsc_store] || {}).with_indifferent_access
  end

  def subsc_store_config
    client_cfg = owning_client&.subsc_store_config || {}.with_indifferent_access
    scenario_cfg = scenario_subsc_store_config
    merged = client_cfg.merge(scenario_cfg)
    client_upsell = (client_cfg[:upsell] || client_cfg["upsell"] || {}).with_indifferent_access
    scenario_upsell = (scenario_cfg[:upsell] || scenario_cfg["upsell"] || {}).with_indifferent_access
    merged[:upsell] = client_upsell.merge(scenario_upsell)
    merged.with_indifferent_access
  end

  def merged_extra_config_with(client)
    scenario_hash = stringify_config_hash(extra_config_hash)
    client_hash = stringify_config_hash(client&.extra_config_hash)
    merged = scenario_hash.merge(client_hash)
    scenario_subsc = stringify_config_hash(scenario_hash["subsc_store"])
    client_subsc = stringify_config_hash(client_hash["subsc_store"])
    merged_subsc = client_subsc.merge(scenario_subsc)
    merged_subsc["upsell"] = stringify_config_hash(client_subsc["upsell"]).merge(stringify_config_hash(scenario_subsc["upsell"]))
    merged["subsc_store"] = merged_subsc
    merged
  end

  def resolved_order_execution_mode
    OrderExecutionMode.resolve(owning_client, self)
  end

  def upsell_available?
    ActiveModel::Type::Boolean.new.cast(subsc_store_config.dig("upsell", "enabled"))
  end

  def shopify_payment_merchandise_context?
    uid = chatbot&.user_id
    return false unless uid
    return false unless (scenario_type.presence || "payment").to_s == "payment"
    Client.get_cart_system_by_user_id(uid).to_s == "shopify"
  end

  def merchandise_id_for_api
    return merchandise_id if chatbot&.user&.client&.lexica?
    return nil unless shopify_payment_merchandise_context?
    merchandise_id
  end

  def product_id_cross_sell_for_api
    return nil unless shopify_payment_merchandise_context?
    return nil unless is_used_crosssell
    product_id_cross_sell
  end

  private

  def assign_default_subsc_store_api_configuration
    return if subsc_store_api_configuration_id.present?

    client = owning_client
    return unless client&.subsc_store?
    return unless OrderExecutionMode.resolve(client, self) == :api_only

    default_config = client.subsc_store_api_configurations.order(:id).first
    self.subsc_store_api_configuration_id = default_config.id if default_config.present?
  end

  def subsc_store_api_configuration_must_belong_to_client
    return if subsc_store_api_configuration_id.blank?

    client = owning_client
    return if client.blank?
    return if subsc_store_api_configuration&.client_id == client.id

    errors.add(:subsc_store_api_configuration_id, "は所属クライアントの設定を選択してください")
  end

  def subsc_store_api_configuration_required_for_api_only
    return unless requires_subsc_store_api_configuration?
    return if subsc_store_api_ready?

    errors.add(:subsc_store_api_configuration_id, "を選択してください（サブスクストア APIのみ）")
  end

  def subsc_store_product_config_complete?
    return true unless requires_subsc_store_api_configuration?

    cfg = scenario_subsc_store_config
    item_kind = (cfg["item_kind"].presence || cfg[:item_kind].presence || "products").to_s
    merch_id = cfg["merchandise_id"].presence || cfg[:merchandise_id].presence || self.merchandise_id
    course_id = cfg["course_id"].presence || cfg[:course_id].presence

    return merch_id.present? if item_kind == "products"

    course_id.present?
  end

  def stringify_config_hash(value)
    return {} if value.blank? || !value.respond_to?(:stringify_keys)

    value.stringify_keys
  end
end
