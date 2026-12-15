module Api
  module V2
    module Users
      class OmniauthFacebook
        def self.call(access_token:)
          new(access_token: access_token).call
        end

        def initialize(access_token:)
          @access_token = access_token
        end

        def call
          auth_params = fetch_auth_params
          return ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.fail_to_login")) if auth_params.blank?

          auth_struct = build_auth_struct(auth_params)
          user = User.from_omniauth(auth_struct)
          if user.email.blank?
            tmp_user = User.find_by email: identity_uid(auth_struct).to_s + "@rikai.technology"
            if tmp_user.present?
              user = tmp_user
            else
              user.email = identity_uid(auth_struct).to_s + "@rikai.technology"
              user.save
            end
          end
          user.identities.create(identity_hash(auth_struct))
          auth_token = JsonWebToken.encode(user_id: user.id)
          refresh_token = JsonWebToken.encode_refresh(user_id: user.id)
          ::Api::V2::Result.ok(
            message: I18n.t("api.v2.messages.success"),
            user: user,
            token: auth_token,
            refresh_token: refresh_token
          )
        rescue StandardError => e
          Rails.logger.error(
            "::Api::V2::Users::OmniauthFacebook failed error=#{e.class}: #{e.message}"
          )
          ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.fail_to_login"))
        end

        private

        def fetch_auth_params
          require "net/http"
          require "uri"

          graph_url = "#{FacebookManager::GraphApiClient.base_url}/me"
          uri = URI("#{graph_url}?access_token=#{@access_token}&fields=id,name,email,picture")
          response = Net::HTTP.get_response(uri)
          return nil unless response.is_a?(Net::HTTPSuccess)

          raw_info = JSON.parse(response.body)
          return nil if raw_info["error"].present?

          auth_params = { info: {} }
          auth_params[:info].merge! raw_info
          auth_params[:info][:id] = raw_info["id"]
          auth_params[:info][:image] = raw_info["picture"]["data"]["url"]
          auth_params
        end

        def build_auth_struct(auth_params)
          JSON.parse(auth_params.to_json, object_class: OpenStruct)
        end

        def identity_hash(auth_struct)
          {
            provider: auth_struct.info.provider,
            uid: auth_struct.info.uid
          }
        end

        def identity_uid(auth_struct)
          auth_struct.info.uid
        end
      end
    end
  end
end