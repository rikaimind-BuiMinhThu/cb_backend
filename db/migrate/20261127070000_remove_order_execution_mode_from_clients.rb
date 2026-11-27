class RemoveOrderExecutionModeFromClients < ActiveRecord::Migration[7.0]
  def change
    remove_column :clients, :order_execution_mode, :integer, default: 3, null: false
  end
end
