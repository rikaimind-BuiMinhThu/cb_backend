# frozen_string_literal: true

require "rails_helper"

RSpec.describe SubscStoreApiConfiguration do
  it "stores catalog_snapshot larger than MySQL TEXT" do
    column = ActiveRecord::Base.connection.columns(:subsc_store_api_configurations).find do |item|
      item.name == "catalog_snapshot"
    end

    expect(column.sql_type).to eq("mediumtext")
    expect(column.limit).to be > 65_535
  end
end
