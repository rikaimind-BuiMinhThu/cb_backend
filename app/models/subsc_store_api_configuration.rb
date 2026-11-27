class SubscStoreApiConfiguration < ApplicationRecord
  EMPTY_CATALOG = {
    "products" => [],
    "regular_courses" => [],
    "distribution_courses" => [],
    "frequencies" => []
  }.freeze

  belongs_to :client
  has_many :scenarios, dependent: :nullify

  attr_encrypted :api_client_id, key: :encryption_key
  attr_encrypted :api_client_secret, key: :encryption_key

  validates :name, presence: true
  validates :shop_url, presence: true
  validates :api_client_id, presence: true
  validates :api_client_secret, presence: true

  def credentials_complete?
    shop_url.present? && api_client_id.present? && api_client_secret.present?
  end

  def as_credentials
    SubscStore::Credentials.from(self)
  end

  def as_admin_json
    {
      id: id,
      name: name,
      shop_url: shop_url,
      api_client_id: api_client_id,
      api_client_secret: api_client_secret,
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
    raise SubscStore::Error, "ショップURL / クライアントID / クライアントシークレット を入力してください" unless credentials.complete?

    snapshot = SubscStore::Catalog.new(SubscStore::HttpClient.new(credentials)).as_json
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
