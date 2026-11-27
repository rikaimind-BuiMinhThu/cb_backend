require "test_helper"

class OrderExecutionModeTest < ActiveSupport::TestCase
  test "resolve uses scenario order_execution_mode" do
    scenario = Scenario.new(order_execution_mode: :api_only)
    assert_equal :api_only, OrderExecutionMode.resolve(scenario)
  end

  test "resolve defaults to rpa when scenario mode blank" do
    assert_equal :rpa, OrderExecutionMode.resolve(nil)
    assert_equal :rpa, OrderExecutionMode.resolve(Scenario.new)
  end
end
