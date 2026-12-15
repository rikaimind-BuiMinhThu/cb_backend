module Api
  module V2
    module SystemSettings
      class LexicaChromeLimit
        def self.call(action:, value: nil)
          new(action: action, value: value).call
        end

        def initialize(action:, value:)
          @action = action
          @value = value
        end

        def call
          case @action.to_sym
          when :show
            ::Api::V2::Result.ok(data: { lexica_max_chrome: ::Api::V2::Lexica::ClientChromeLimit.read_global })
          when :update
            written = ::Api::V2::Lexica::ClientChromeLimit.write_global(@value)
            ::Api::V2::Result.ok(data: { lexica_max_chrome: written })
          else
            ::Api::V2::Result.bad_request(message: I18n.t("api.v2.messages.unknown_action"))
          end
        end
      end
    end
  end
end
