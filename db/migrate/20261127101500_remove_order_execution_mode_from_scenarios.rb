class RemoveOrderExecutionModeFromScenarios < ActiveRecord::Migration[7.0]
  # order_execution_mode: undecided/NULL→rpa, fukushashiki_only=1, api_only=2, rpa=3
  # execution_policy: rpa=0, fukushashiki=1, api=2
  SUBSC_STORE_CART = 2

  def up
    say_with_time "copy SubscStore order_execution_mode onto execution_policy" do
      execute <<~SQL.squish
        UPDATE scenarios
        INNER JOIN chatbots ON chatbots.id = scenarios.chatbot_id
        INNER JOIN users ON users.id = chatbots.user_id
        INNER JOIN clients ON clients.id = users.client_id
        SET
          scenarios.execution_policy = CASE
            WHEN scenarios.order_execution_mode = 1 THEN 1
            WHEN scenarios.order_execution_mode = 2 THEN 2
            ELSE 0
          END,
          scenarios.is_used_fukushashiki = CASE
            WHEN scenarios.order_execution_mode = 1 THEN TRUE
            ELSE FALSE
          END
        WHERE clients.cart_system = #{SUBSC_STORE_CART}
      SQL
    end

    remove_column :scenarios, :order_execution_mode, :integer
  end

  def down
    add_column :scenarios, :order_execution_mode, :integer

    say_with_time "restore SubscStore order_execution_mode from execution_policy" do
      execute <<~SQL.squish
        UPDATE scenarios
        INNER JOIN chatbots ON chatbots.id = scenarios.chatbot_id
        INNER JOIN users ON users.id = chatbots.user_id
        INNER JOIN clients ON clients.id = users.client_id
        SET scenarios.order_execution_mode = CASE
          WHEN scenarios.execution_policy = 1 THEN 1
          WHEN scenarios.execution_policy = 2 THEN 2
          WHEN scenarios.execution_policy = 0 THEN 3
          ELSE NULL
        END
        WHERE clients.cart_system = #{SUBSC_STORE_CART}
      SQL
    end
  end
end
