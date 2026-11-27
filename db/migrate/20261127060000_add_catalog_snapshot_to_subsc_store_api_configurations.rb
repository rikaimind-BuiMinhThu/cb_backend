class AddCatalogSnapshotToSubscStoreApiConfigurations < ActiveRecord::Migration[7.0]
  def change
    add_column :subsc_store_api_configurations, :catalog_snapshot, :text
    add_column :subsc_store_api_configurations, :catalog_fetched_at, :datetime
  end
end
