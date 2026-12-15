class SubscStoreApiConfiguration < ApplicationRecord
  EMPTY_CATALOG = {
    "products" => [],
    "regular_courses" => [],
    "distribution_courses" => [],
    "frequencies" => []
  }.freeze
  MASKED_SECRET = "********".freeze

  belongs_to :client
  has_many :scenarios, dependent: :nullify

  attr_encrypted :api_client_id, key: :encryption_key
  attr_encrypted :api_client_secret, key: :encryption_key

  validates :name, presence: true
  validates :shop_url, presence: true
  validates :api_client_id, presence: true
  validates :api_client_secret, presence: true

  def self.blank_or_masked_secret?(value)
    secret = value.to_s
    secret.blank? || secret == MASKED_SECRET
  end

  before_destroy :ensure_not_in_use!

  def credentials_complete?
    shop_url.present? && api_client_id.present? && api_client_secret.present?
  end

  def scenario_usage_count
    scenarios.count
  end

  def order_usage_count
    Order.where(scenario_id: scenarios.select(:id)).count
  end

  def in_use?
    scenario_usage_count.positive? || order_usage_count.positive?
  end

  def deletion_blocked_reason
    return nil unless in_use?

    parts = []
    if scenario_usage_count.positive?
      parts << I18n.t("api.v2.messages.subsc_store_config_in_use_scenarios", count: scenario_usage_count)
    end
    if order_usage_count.positive?
      parts << I18n.t("api.v2.messages.subsc_store_config_in_use_orders", count: order_usage_count)
    end
    I18n.t("api.v2.messages.subsc_store_config_in_use", parts: parts.join("・"))
  end

  def usage_summary
    {
      deletable: !in_use?,
      message: deletion_blocked_reason,
      scenario_count: scenario_usage_count,
      order_count: order_usage_count
    }
  end

  def ensure_not_in_use!
    reason = deletion_blocked_reason
    return if reason.blank?

    errors.add(:base, reason)
    throw :abort
  end

  def as_credentials
    Api::V2::SubscStore::Credentials.from(self)
  end

  def as_admin_json
    {
      id: id,
      name: name,
      shop_url: shop_url,
      api_client_id: api_client_id,
      api_client_secret: api_client_secret.present? ? MASKED_SECRET : "",
      api_client_secret_set: api_client_secret.present?,
      catalog_fetched_at: catalog_fetched_at,
      created_at: created_at,
      updated_at: updated_at
    }
  end

  def cached_catalog
    return EMPTY_CATALOG.deep_dup if catalog_snapshot.blank?

    parsed = JSON.parse(catalog_snapshot)
    return EMPTY_CATALOG.deep_dup unless parsed.is_a?(Hash)

    EMPTY_CATALOG.merge(parsed.stringify_keys.slice(*EMPTY_CATALOG.keys))
  rescue JSON::ParserError
    EMPTY_CATALOG.deep_dup
  end

  def refresh_catalog!
    credentials = as_credentials
    raise Api::V2::SubscStore::Error, I18n.t("api.v2.messages.subsc_store_credentials_required") unless credentials.complete?

    snapshot = Api::V2::SubscStore::Catalog.new(Api::V2::SubscStore::HttpClient.new(credentials)).as_json
    update!(
      catalog_snapshot: JSON.generate(snapshot),
      catalog_fetched_at: Time.current
    )
    cached_catalog
  end

  def encryption_key
    self.class.encryption_key
  end

  def self.encryption_key
    Digest::SHA256.digest(Rails.application.secret_key_base)
  end
end
