module Api
  module V2
    module InstagramSettings
      class Profile
        def self.call(instagram_account:)
          new(instagram_account: instagram_account).call
        end

        def initialize(instagram_account:)
          @instagram_account = instagram_account
        end

        def call
          if @instagram_account.blank?
            return Api::V2::Result.unprocessable(message: "You need connect instagram account first")
          end
          if @instagram_account.page_access_token.blank?
            return Api::V2::Result.unprocessable(message: "Missing page access token")
          end

          result = FacebookManager::GraphApiClient.new(@instagram_account.page_access_token).get(
            @instagram_account.ig_id.to_s,
            fields: "id,username,ig_id,name,profile_picture_url"
          )
          unless result[:success]
            return Api::V2::Result.new(
              body: {
                message: result.dig(:error, :message),
                meta_error: result[:error]
              },
              status: :unprocessable_entity
            )
          end

          Api::V2::Result.ok(data: result[:data])
        end
      end
    end
  end
end
