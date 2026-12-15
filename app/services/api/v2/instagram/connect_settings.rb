module Api
  module V2
    module Instagram
      class ConnectSettings
        def self.call(action:, current_user:, params:, setting_params: nil)
          new(current_user: current_user, params: params, setting_params: setting_params).public_send(action)
        end

        def initialize(current_user:, params:, setting_params: nil)
          @current_user = current_user
          @params = params
          @setting_params = setting_params
        end

        def index
          accounts = InstagramAccount.where(user_id: @current_user.id).includes(
            post_comment_bag: :message_group,
            story_comment_bag: :message_group,
            live_comment_bag: :message_group,
            default_reply_bag: :message_group
          )
          ::Api::V2::Result.ok(data: accounts.map { |account| index_row(account) })
        end

        def profile
          instagram_account = @current_user.instagram_account
          if instagram_account.blank?
            return ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.you_need_connect_instagram_account_first"))
          end
          if instagram_account.page_access_token.blank?
            return ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.missing_page_access_token"))
          end

          result = FacebookManager::GraphApiClient.new(instagram_account.page_access_token).get(
            instagram_account.ig_id.to_s,
            fields: "id,username,ig_id,name,profile_picture_url"
          )
          unless result[:success]
            return meta_error(result)
          end

          ::Api::V2::Result.ok(data: result[:data])
        end

        def show
          instagram_account, error = owned_account
          return error if error

          ::Api::V2::Result.ok(data: instagram_account)
        end

        def update
          instagram_account, error = owned_account(I18n.t("api.v2.messages.cannot_find_instagram_account"))
          return error if error

          unless instagram_account.update(
            post_comment_bag_id: @setting_params[:post_comment_bag_id].presence,
            story_comment_bag_id: @setting_params[:story_comment_bag_id].presence,
            live_comment_bag_id: @setting_params[:live_comment_bag_id].presence,
            default_reply_bag_id: @setting_params[:default_reply_bag_id].presence
          )
            return ::Api::V2::Result.unprocessable(message: instagram_account.errors.full_messages)
          end

          ::Api::V2::Result.ok(data: instagram_account.reload)
        end

        def change_status
          instagram_account, error = owned_account(I18n.t("api.v2.messages.cannot_find_instagram_account"))
          return error if error

          instagram_setting = @params[:instagram_setting]
          if invalid_status?(instagram_setting)
            return ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.invalid_data"))
          end

          assign_status(instagram_account, :post_comment_bag_status, instagram_setting[:post_comment_bag_status])
          assign_status(instagram_account, :story_comment_bag_status, instagram_setting[:story_comment_bag_status])
          assign_status(instagram_account, :live_comment_bag_status, instagram_setting[:live_comment_bag_status])
          return ::Api::V2::Result.ok(data: instagram_account) if instagram_account.save

          ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.error_3"))
        end

        def logout_fb
          ig_account = InstagramAccount.find_by(ig_id: @params[:ig_id], user_id: @current_user.id)
          ig_account.update(page_access_token: nil) if ig_account
          return ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_instagram_account")) if ig_account.blank?

          ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.logout_success"))
        end

        def connect
          return ::Api::V2::Result.unauthorized(message: I18n.t("api.v2.messages.unauthorized")) if @current_user.blank?

          granted_scopes = extract_granted_scopes(@params[:fb_AuthResponse])
          Rails.logger.info(
            "[instagram_connect] user_id=#{@current_user.id} ig_id=#{@params[:ig_id]} " \
            "page_id=#{@params[:page_id]} grantedScopes=#{granted_scopes}"
          )

          result = FacebookManager::InstagramSetting.new(
            @params[:fb_AuthResponse],
            @params[:page_id],
            @params[:ig_id],
            @current_user.id,
            page_access_token: @params[:page_access_token]
          ).connect

          if result != 1
            Rails.logger.warn("[instagram_connect] failed: #{result} grantedScopes=#{granted_scopes}")
            return ::Api::V2::Result.new(
              body: { message: result.to_s, granted_scopes: granted_scopes },
              status: :unprocessable_entity
            )
          end

          ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success_2"), granted_scopes: granted_scopes)
        rescue ActiveRecord::ActiveRecordError => e
          Rails.logger.error("[instagram_connect] #{e.class}: #{e.message}")
          ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.database_error", error: e.message))
        rescue StandardError => e
          Rails.logger.error("[instagram_connect] #{e.class}: #{e.message}")
          ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.connect_failed", error: e.message))
        end

        def destroy
          instagram_account, error = owned_account
          return error if error

          if instagram_account.destroy
            ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success_2"))
          else
            ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.fail_2"))
          end
        end

        private

        def owned_account(missing = nil)
          missing ||= I18n.t("api.v2.messages.cannot_find_instagram_setting")
          instagram_account = InstagramAccount.find_by(id: @params[:id])
          return [nil, ::Api::V2::Result.not_found(message: missing)] if instagram_account.blank?
          if instagram_account.user_id != @current_user.id
            return [nil, ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.user_cant_permission"))]
          end

          [instagram_account, nil]
        end

        def invalid_status?(instagram_setting)
          invalid_enum?(InstagramAccount.post_comment_bag_statuses, instagram_setting[:post_comment_bag_status]) ||
            invalid_enum?(InstagramAccount.story_comment_bag_statuses, instagram_setting[:story_comment_bag_status]) ||
            invalid_enum?(InstagramAccount.live_comment_bag_statuses, instagram_setting[:live_comment_bag_status])
        end

        def invalid_enum?(enum_map, value)
          value.present? && enum_map.exclude?(value)
        end

        def assign_status(instagram_account, attribute, value)
          return if value.nil?

          instagram_account.public_send("#{attribute}=", value)
        end

        def index_row(account)
          row = account.as_json
          append_group(row, account.post_comment_bag, "post_comment")
          append_group(row, account.story_comment_bag, "story_comment")
          append_group(row, account.live_comment_bag, "live_comment")
          append_group(row, account.default_reply_bag, "default_reply")
          row
        end

        def append_group(row, bag, prefix)
          return if bag.blank?

          group = bag.message_group
          row["#{prefix}_group_id"] = group&.id
          row["#{prefix}_group_name"] = group&.group_name
        end

        def extract_granted_scopes(fb_auth_response)
          return nil if fb_auth_response.blank?

          raw = fb_auth_response.respond_to?(:to_unsafe_h) ? fb_auth_response.to_unsafe_h : fb_auth_response
          raw = raw.with_indifferent_access if raw.respond_to?(:with_indifferent_access)
          raw[:grantedScopes] || raw["grantedScopes"]
        end

        def meta_error(result)
          ::Api::V2::Result.new(
            body: {
              message: result.dig(:error, :message),
              meta_error: result[:error]
            },
            status: :unprocessable_entity
          )
        end
      end
    end
  end
end
