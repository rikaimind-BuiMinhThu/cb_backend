class EncryptSubscStoreApiConfigurationCredentials < ActiveRecord::Migration[7.0]
  class MigrationConfig < ActiveRecord::Base
    self.table_name = "subsc_store_api_configurations"

    attr_encrypted :api_client_id, key: :encryption_key
    attr_encrypted :api_client_secret, key: :encryption_key

    def encryption_key
      Digest::SHA256.digest(Rails.application.secret_key_base)
    end
  end

  def up
    return unless table_exists?(:subsc_store_api_configurations)
    return if column_exists?(:subsc_store_api_configurations, :encrypted_api_client_id)
    return unless column_exists?(:subsc_store_api_configurations, :api_client_id)

    add_column :subsc_store_api_configurations, :encrypted_api_client_id, :text
    add_column :subsc_store_api_configurations, :encrypted_api_client_id_iv, :string
    add_column :subsc_store_api_configurations, :encrypted_api_client_secret, :text
    add_column :subsc_store_api_configurations, :encrypted_api_client_secret_iv, :string

    MigrationConfig.reset_column_information
    MigrationConfig.find_each do |row|
      plain_id = row.read_attribute(:api_client_id)
      plain_secret = row.read_attribute(:api_client_secret)
      row.api_client_id = plain_id
      row.api_client_secret = plain_secret
      row.save!(validate: false)
    end

    change_column_null :subsc_store_api_configurations, :encrypted_api_client_id, false
    change_column_null :subsc_store_api_configurations, :encrypted_api_client_id_iv, false
    change_column_null :subsc_store_api_configurations, :encrypted_api_client_secret, false
    change_column_null :subsc_store_api_configurations, :encrypted_api_client_secret_iv, false

    remove_column :subsc_store_api_configurations, :api_client_id
    remove_column :subsc_store_api_configurations, :api_client_secret
  end

  def down
    return unless table_exists?(:subsc_store_api_configurations)
    return unless column_exists?(:subsc_store_api_configurations, :encrypted_api_client_id)
    return if column_exists?(:subsc_store_api_configurations, :api_client_id)

    add_column :subsc_store_api_configurations, :api_client_id, :string
    add_column :subsc_store_api_configurations, :api_client_secret, :string

    MigrationConfig.reset_column_information
    MigrationConfig.find_each do |row|
      row.update_columns(
        api_client_id: row.api_client_id,
        api_client_secret: row.api_client_secret
      )
    end

    change_column_null :subsc_store_api_configurations, :api_client_id, false
    change_column_null :subsc_store_api_configurations, :api_client_secret, false

    remove_column :subsc_store_api_configurations, :encrypted_api_client_id
    remove_column :subsc_store_api_configurations, :encrypted_api_client_id_iv
    remove_column :subsc_store_api_configurations, :encrypted_api_client_secret
    remove_column :subsc_store_api_configurations, :encrypted_api_client_secret_iv
  end
end
