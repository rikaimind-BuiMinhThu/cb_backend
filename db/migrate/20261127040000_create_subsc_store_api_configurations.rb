class CreateSubscStoreApiConfigurations < ActiveRecord::Migration[7.0]
  def up
    create_table :subsc_store_api_configurations do |t|
      t.references :client, null: false, foreign_key: true, index: true
      t.string :name, null: false
      t.string :shop_url, null: false
      t.text :encrypted_api_client_id, null: false
      t.string :encrypted_api_client_id_iv, null: false
      t.text :encrypted_api_client_secret, null: false
      t.string :encrypted_api_client_secret_iv, null: false
      t.timestamps
    end

    add_reference :scenarios, :subsc_store_api_configuration, foreign_key: true, index: true

    say_with_time "backfill SubscStore API configurations from clients" do
      SubscStoreApiConfiguration.reset_column_information
      subsc_store_enum = 2
      Client.unscoped.where(cart_system: subsc_store_enum, deleted_at: nil).find_each do |client|
        next if client.shop_url.blank? || client.client_id.blank? || client.client_secret.blank?

        client.subsc_store_api_configurations.create!(
          name: "デフォルト",
          shop_url: client.shop_url,
          api_client_id: client.client_id,
          api_client_secret: client.client_secret
        )
      end
    end
  end

  def down
    remove_reference :scenarios, :subsc_store_api_configuration, foreign_key: true
    drop_table :subsc_store_api_configurations
  end
end
