module Api
  module V2
    module InstagramSettings
      class Connect
        def self.call(user_id:, ig_id:, page_id:, page_access_token:, fb_auth_response:)
          new(
            user_id: user_id,
            ig_id: ig_id,
            page_id: page_id,
            page_access_token: page_access_token,
            fb_auth_response: fb_auth_response
          ).call
        end

        def initialize(user_id:, ig_id:, page_id:, page_access_token:, fb_auth_response:)
          @user_id = user_id
          @ig_id = ig_id
          @page_id = page_id
          @page_access_token = page_access_token
          @fb_auth_response = fb_auth_response
        end

        def call
          granted_scopes = extract_granted_scopes(@fb_auth_response)
          Rails.logger.info(
            "[instagram_connect] user_id=#{@user_id} ig_id=#{@ig_id} page_id=#{@page_id} grantedScopes=#{granted_scopes}"
          )
          result = FacebookManager::InstagramSetting.new(
            @fb_auth_response,
            @page_id,
            @ig_id,
            @user_id,
            page_access_token: @page_access_token
          ).connect
          if result != 1
            Rails.logger.warn("[instagram_connect] failed: #{result} grantedScopes=#{granted_scopes}")
            return ::Api::V2::Result.new(
              body: { message: result.to_s, granted_scopes: granted_scopes },
              status: :unprocessable_entity
            )
          end

          ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success_2"), granted_scopes: granted_scopes)
        rescue ActiveRecord::ActiveRecordError => error
          Rails.logger.error("[instagram_connect] #{error.class}: #{error.message}")
          ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.database_error", error: error.message))
        rescue StandardError => error
          Rails.logger.error("[instagram_connect] #{error.class}: #{error.message}")
          ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.connect_failed", error: error.message))
        end

        private

        def extract_granted_scopes(fb_auth_response)
          return nil if fb_auth_response.blank?

          raw = fb_auth_response.respond_to?(:to_unsafe_h) ? fb_auth_response.to_unsafe_h : fb_auth_response
          raw = raw.with_indifferent_access if raw.respond_to?(:with_indifferent_access)
          raw[:grantedScopes] || raw["grantedScopes"]
        end
      end
    end
  end
end
