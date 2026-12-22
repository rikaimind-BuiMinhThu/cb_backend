# frozen_string_literal: true

class ChangeCatalogSnapshotToMediumtext < ActiveRecord::Migration[7.0]
  def up
    change_column :subsc_store_api_configurations, :catalog_snapshot, :mediumtext
  end

  def down
    change_column :subsc_store_api_configurations, :catalog_snapshot, :text
  end
end
