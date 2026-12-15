module Api
  module V2
    module Instagram
      class SyncPersistentMenus
        def self.call(action:, current_user:, params:, menu_params: nil)
          new(current_user: current_user, params: params, menu_params: menu_params).public_send(action)
        end

        def initialize(current_user:, params:, menu_params: nil)
          @current_user = current_user
          @params = params
          @menu_params = menu_params
        end

        def index
          menus = PersistentMenu.where(instagram_account_id: @current_user.instagram_account.id)
                                .includes(message_bag: :message_group)
          ::Api::V2::Result.ok(data: menus.map { |menu| menu_json(menu) })
        end

        def create
          persistent_menu = PersistentMenu.new(normalized_params)
          persistent_menu.instagram_account_id = @current_user.instagram_account.id
          unless PersistentMenu.validate_size!(persistent_menu.instagram_account_id)
            return ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.cannot_create_more"))
          end
          return ::Api::V2::Result.ok(data: persistent_menu) if persistent_menu.save

          ::Api::V2::Result.unprocessable(message: persistent_menu.errors.full_messages)
        end

        def show
          persistent_menu, error = owned_menu
          return error if error

          ::Api::V2::Result.ok(data: persistent_menu)
        end

        def update
          persistent_menu, error = owned_menu
          return error if error

          if persistent_menu.update(normalized_params)
            ::Api::V2::Result.ok(data: persistent_menu)
          else
            ::Api::V2::Result.unprocessable(message: persistent_menu.errors.full_messages)
          end
        end

        def destroy
          persistent_menu, error = owned_menu
          return error if error

          if persistent_menu.destroy
            ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success_2"))
          else
            ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.something_went_wrong_2"))
          end
        end

        def status
          return ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.user_cant_permission")) unless authorized_for_ig?(@params[:ig_id])

          result = messenger_profile_service(@params[:ig_id]).persistent_menu_status
          return meta_error(result) unless result[:success]

          ::Api::V2::Result.ok(instagram_persistent_menus: result[:data])
        end

        def turn_on
          return ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.user_cant_permission")) unless authorized_for_ig?(@params[:ig_id])

          call_to_actions = build_persistent_menu_actions
          if call_to_actions.blank?
            return ::Api::V2::Result.new(
              body: { instagram_persistent_menu: "persistent_menu is blank" },
              status: :unprocessable_entity
            )
          end

          result = messenger_profile_service(@params[:ig_id]).publish_persistent_menu(call_to_actions)
          return meta_error(result) unless result[:success]

          ::Api::V2::Result.ok(instagram_persistent_menu: result[:data])
        end

        def turn_off
          return ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.user_cant_permission")) unless authorized_for_ig?(@params[:ig_id])

          result = messenger_profile_service(@params[:ig_id]).remove_persistent_menu
          return meta_error(result) unless result[:success]

          ::Api::V2::Result.ok(instagram_persistent_menu: result[:data])
        end

        private

        def normalized_params
          attrs = @menu_params.to_h
          attrs["message_bag_id"] = attrs["message_bag_id"].presence if attrs.key?("message_bag_id")
          attrs
        end

        def owned_menu
          persistent_menu = PersistentMenu.find_by(id: @params[:id])
          return [nil, ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_persistent_menu"))] if persistent_menu.blank?
          if persistent_menu.instagram_account_id != @current_user.instagram_account.id
            return [nil, ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.user_cant_permission"))]
          end

          [persistent_menu, nil]
        end

        def authorized_for_ig?(ig_id)
          @current_user.instagram_account.ig_id == ig_id
        end

        def messenger_profile_service(ig_id)
          access_token = InstagramAccount.find_by(ig_id: ig_id).page_access_token
          FacebookManager::MessengerProfileService.new(access_token)
        end

        def build_persistent_menu_actions
          PersistentMenu.where(instagram_account: @current_user.instagram_account).flat_map do |persistent_menu|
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

        def menu_json(menu)
          row = menu.as_json(only: %i[id title message_bag_id url is_support instagram_account_id created_at updated_at])
          return row if menu.message_bag_id.blank?

          row["message_bag_name"] = menu.message_bag&.bag_name
          message_group = menu.message_bag&.message_group
          if message_group.present?
            row["message_group_id"] = message_group.id
            row["message_group_name"] = message_group.group_name
          end
          row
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
