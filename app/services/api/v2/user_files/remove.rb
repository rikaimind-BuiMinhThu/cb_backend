module Api
  module V2
    module UserFiles
      class Remove
        def self.call(user_file:)
          new(user_file: user_file).call
        end

        def initialize(user_file:)
          @user_file = user_file
        end

        def call
          @user_file.destroy!
          ::Api::V2::AmazonWebServices::DeleteFileS3.new(@user_file.file_url).call
          ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success_3"))
        rescue StandardError => error
          Rails.logger.error(
            "[::Api::V2::UserFiles::Remove] user_file_id=#{@user_file.id} error=#{error.class}: #{error.message}"
          )
          ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.error_3"))
        end
      end
    end
  end
end
