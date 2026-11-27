module OrderExecutionMode
  MODES = {
    undecided: 0,
    fukushashiki_only: 1,
    api_only: 2,
    rpa: 3
  }.freeze

  module_function

  def resolve(scenario = nil)
    scenario_mode = normalize(scenario&.order_execution_mode)
    return scenario_mode if scenario_mode.present?

    :rpa
  end

  def normalize(value)
    return nil if value.blank?

    key = value.to_s.to_sym
    return key if MODES.key?(key)

    numeric = value.to_i
    MODES.key(numeric)
  end
end
