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
          AmazonWebServices::DeleteFileS3.new(@user_file.file_url).call
          Api::V2::Result.ok(message: "success")
        rescue StandardError => error
          Rails.logger.error(
            "[Api::V2::UserFiles::Remove] user_file_id=#{@user_file.id} error=#{error.class}: #{error.message}"
          )
          Api::V2::Result.unprocessable(message: "error")
        end
      end
    end
  end
end
