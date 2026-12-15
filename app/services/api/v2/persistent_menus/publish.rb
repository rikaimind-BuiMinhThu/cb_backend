module Api
  module V2
    module PersistentMenus
      class Publish
        def self.status(instagram_account:, ig_id:)
          new(instagram_account: instagram_account, ig_id: ig_id).status
        end

        def self.turn_on(instagram_account:, ig_id:)
          new(instagram_account: instagram_account, ig_id: ig_id).turn_on
        end

        def self.turn_off(instagram_account:, ig_id:)
          new(instagram_account: instagram_account, ig_id: ig_id).turn_off
        end

        def initialize(instagram_account:, ig_id:)
          @instagram_account = instagram_account
          @ig_id = ig_id
        end

        def status
          result = messenger_profile_service.persistent_menu_status
          return meta_error(result) unless result[:success]

          ::Api::V2::Result.ok(instagram_persistent_menus: result[:data])
        end

        def turn_on
          call_to_actions = build_actions
          if call_to_actions.blank?
            return ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.persistent_menu_is_blank"))
          end

          result = messenger_profile_service.publish_persistent_menu(call_to_actions)
          return meta_error(result) unless result[:success]

          ::Api::V2::Result.ok(instagram_persistent_menu: result[:data])
        end

        def turn_off
          result = messenger_profile_service.remove_persistent_menu
          return meta_error(result) unless result[:success]

          ::Api::V2::Result.ok(instagram_persistent_menu: result[:data])
        end

        private

        def messenger_profile_service
          access_token = InstagramAccount.find_by(ig_id: @ig_id).page_access_token
          FacebookManager::MessengerProfileService.new(access_token)
        end

        def build_actions
          PersistentMenu.where(instagram_account: @instagram_account).flat_map do |persistent_menu|
            actions = []
            if persistent_menu.url.present?
              actions << { type: "web_url", title: persistent_menu.title, url: persistent_menu.url }
            elsif persistent_menu.message_bag_id.present?
              payload_hash = { message_bag_id: persistent_menu.message_bag_id, is_support: persistent_menu.is_support }
              actions << { type: "postback", title: persistent_menu.title, payload: payload_hash.to_json }
            end
            actions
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
