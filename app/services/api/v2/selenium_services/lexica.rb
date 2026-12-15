module Api
  module V2
    module SeleniumServices
  module Lexica
    PATHS = %w[first_time new existing].freeze

    def self.build(scenario, conversations, sink: nil)
      path = extract_path(conversations)
      klass =
        case path
        when "first_time" then FirstTime
        when "new" then NewMember
        when "existing" then Existing
        else
          raise ArgumentError, "unknown lexica path: #{path.inspect}"
        end
      klass.new(scenario, conversations, sink: sink)
    end

    def self.extract_path(conversations)
      # Prefer last non-blank path: earlier radio submits can persist empty rows.
      path_rows = conversations.select { |c| %w[path order_path].include?(c.data_input_name.to_s) }
      raw = path_rows.reverse_each.map { |c| c.value.to_s.strip }.find(&:present?)
      value = raw.to_s
      # Guest-only scenarios omit the path radio; Lexica cart is first_time.
      return "first_time" if value.blank? && path_rows.empty?
      return value if PATHS.include?(value)

      mapped = {
        "1" => "first_time",
        "2" => "new",
        "3" => "existing",
        "はじめて" => "first_time",
        "はじめてご注文（会員にならない）" => "first_time",
        "新規会員" => "new",
        "新規会員登録して注文" => "new",
        "既存会員" => "existing",
        "会員ログインして注文" => "existing"
      }[value]
      raise ArgumentError, "unknown lexica path: #{value.inspect}" unless mapped

      mapped
    end
  end
end
  end
end
