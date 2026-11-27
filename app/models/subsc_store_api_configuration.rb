class SubscStoreApiConfiguration < ApplicationRecord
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
      created_at: created_at,
      updated_at: updated_at
    }
  end

  def encryption_key
    self.class.encryption_key
  end

  def self.encryption_key
    Digest::SHA256.digest(Rails.application.secret_key_base)
  end
end
