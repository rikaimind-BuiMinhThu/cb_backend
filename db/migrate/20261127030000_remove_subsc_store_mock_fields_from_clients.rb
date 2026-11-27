class RemoveSubscStoreMockFieldsFromClients < ActiveRecord::Migration[7.0]
  def change
    remove_column :clients, :is_use_mock_response, :boolean, default: false, null: false
    remove_column :clients, :mock_response, :text
  end
end
