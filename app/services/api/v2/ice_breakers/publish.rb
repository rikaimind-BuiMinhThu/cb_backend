module Api
  module V2
    module IceBreakers
      class Publish
        def self.status(ig_id:)
          new(ig_id: ig_id).status
        end

        def self.turn_on(instagram_account:, ig_id:)
          new(instagram_account: instagram_account, ig_id: ig_id).turn_on
        end

        def self.turn_off(ig_id:)
          new(ig_id: ig_id).turn_off
        end

        def initialize(instagram_account: nil, ig_id:)
          @instagram_account = instagram_account
          @ig_id = ig_id
        end

        def status
          result = messenger_profile_service.ice_breakers_status
          return meta_error(result) unless result[:success]

          ::Api::V2::Result.ok(instagram_ice_breakers: result[:data])
        end

        def turn_on
          call_to_actions = build_actions
          if call_to_actions.blank?
            return ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.ice_breaker_is_blank"))
          end

          result = messenger_profile_service.publish_ice_breakers(call_to_actions)
          return meta_error(result) unless result[:success]

          ::Api::V2::Result.ok(instagram_ice_breaker: result[:data])
        end

        def turn_off
          result = messenger_profile_service.remove_ice_breakers
          return meta_error(result) unless result[:success]

          ::Api::V2::Result.ok(instagram_ice_breaker: result[:data])
        end

        private

        def messenger_profile_service
          access_token = InstagramAccount.find_by(ig_id: @ig_id).page_access_token
          FacebookManager::MessengerProfileService.new(access_token)
        end

        def build_actions
          IceBreaker.where(instagram_account: @instagram_account).map do |ice_breaker|
            payload_hash = { message_bag_id: ice_breaker.message_bag_id }
            { question: ice_breaker.question, payload: payload_hash.to_json }
          end
        end

        def meta_error(result)
          ::Api::V2::Result.new(
            body: {
              message: result.dig(:error, :message) || I18n.t("api.v2.messages.meta_api_request_failed"),
              meta_error: result[:error]
            },
            status: :unprocessable_entity
          )
        end
      end
    end
  end
end
