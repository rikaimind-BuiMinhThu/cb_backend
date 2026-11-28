class CreateSubscStoreApiLogs < ActiveRecord::Migration[7.0]
  def change
    create_table :subsc_store_api_logs, if_not_exists: true do |t|
      t.bigint :client_id, null: false
      t.bigint :chatbot_id, null: false
      t.bigint :scenario_id, null: false
      t.string :user_input_id, null: false
      t.string :api_action, null: false
      t.string :offer_kind, null: false, default: "base"
      t.string :http_method
      t.string :path
      t.text :request_body
      t.text :response_body
      t.integer :http_status
      t.boolean :success, null: false, default: false
      t.string :error_message
      t.boolean :used_mock, null: false, default: false

      t.timestamps
    end

    add_index :subsc_store_api_logs, [:chatbot_id, :created_at], if_not_exists: true
    add_index :subsc_store_api_logs, [:scenario_id, :created_at], if_not_exists: true
    add_index :subsc_store_api_logs, :offer_kind, if_not_exists: true
    add_index :subsc_store_api_logs, :client_id, if_not_exists: true
  end
end
