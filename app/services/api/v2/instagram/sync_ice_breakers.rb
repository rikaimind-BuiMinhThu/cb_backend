module Api
  module V2
    module Instagram
      class SyncIceBreakers
        def self.call(action:, current_user:, params:, ice_breaker_params: nil)
          new(current_user: current_user, params: params, ice_breaker_params: ice_breaker_params).public_send(action)
        end

        def initialize(current_user:, params:, ice_breaker_params: nil)
          @current_user = current_user
          @params = params
          @ice_breaker_params = ice_breaker_params
        end

        def index
          ice_breakers = IceBreaker.where(instagram_account_id: @current_user.instagram_account.id)
                                   .includes(message_bag: :message_group)
          ::Api::V2::Result.ok(data: ice_breakers.map { |ice_breaker| ice_breaker_json(ice_breaker) })
        end

        def create
          ice_breaker = IceBreaker.new(normalized_params)
          ice_breaker.instagram_account_id = @current_user.instagram_account.id
          unless IceBreaker.validate_size!(ice_breaker.instagram_account_id)
            return ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.cannot_create_more"))
          end
          return ::Api::V2::Result.ok(data: ice_breaker) if ice_breaker.save

          ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.something_went_wrong_2"))
        end

        def show
          ice_breaker, error = owned_ice_breaker
          return error if error

          ::Api::V2::Result.ok(data: ice_breaker)
        end

        def update
          ice_breaker, error = owned_ice_breaker
          return error if error

          if ice_breaker.update(normalized_params)
            ::Api::V2::Result.ok(data: ice_breaker)
          else
            ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.something_went_wrong_2"))
          end
        end

        def destroy
          ice_breaker, error = owned_ice_breaker
          return error if error

          if ice_breaker.destroy
            ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success_2"))
          else
            ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.something_went_wrong_2"))
          end
        end

        def status
          return ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.user_cant_permission")) unless authorized_for_ig?(@params[:ig_id])

          result = messenger_profile_service(@params[:ig_id]).ice_breakers_status
          return meta_error(result) unless result[:success]

          ::Api::V2::Result.ok(instagram_ice_breakers: result[:data])
        end

        def turn_on
          return ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.user_cant_permission")) unless authorized_for_ig?(@params[:ig_id])

          call_to_actions = build_ice_breaker_actions
          if call_to_actions.blank?
            return ::Api::V2::Result.new(
              body: { instagram_persistent_menu: "ice_breaker is blank" },
              status: :unprocessable_entity
            )
          end

          result = messenger_profile_service(@params[:ig_id]).publish_ice_breakers(call_to_actions)
          return meta_error(result) unless result[:success]

          ::Api::V2::Result.ok(instagram_ice_breaker: result[:data])
        end

        def turn_off
          return ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.user_cant_permission")) unless authorized_for_ig?(@params[:ig_id])

          result = messenger_profile_service(@params[:ig_id]).remove_ice_breakers
          return meta_error(result) unless result[:success]

          ::Api::V2::Result.ok(instagram_ice_breaker: result[:data])
        end

        private

        def normalized_params
          attrs = @ice_breaker_params.to_h
          attrs["message_bag_id"] = attrs["message_bag_id"].presence if attrs.key?("message_bag_id")
          attrs
        end

        def owned_ice_breaker
          ice_breaker = IceBreaker.find_by(id: @params[:id])
          return [nil, ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_ice_breaker"))] if ice_breaker.blank?
          if ice_breaker.instagram_account_id != @current_user.instagram_account.id
            return [nil, ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.user_cant_permission"))]
          end

          [ice_breaker, nil]
        end

        def authorized_for_ig?(ig_id)
          @current_user.instagram_account.ig_id == ig_id
        end

        def messenger_profile_service(ig_id)
          access_token = InstagramAccount.find_by(ig_id: ig_id).page_access_token
          FacebookManager::MessengerProfileService.new(access_token)
        end

        def build_ice_breaker_actions
          IceBreaker.where(instagram_account: @current_user.instagram_account).map do |ice_breaker|
            payload_hash = { message_bag_id: ice_breaker.message_bag_id }
            { question: ice_breaker.question, payload: payload_hash.to_json }
          end
        end

        def ice_breaker_json(ice_breaker)
          row = ice_breaker.as_json(only: %i[id question message_bag_id instagram_account_id created_at updated_at])
          return row if ice_breaker.message_bag_id.blank?

          row["message_bag_name"] = ice_breaker.message_bag&.bag_name
          message_group = ice_breaker.message_bag&.message_group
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
