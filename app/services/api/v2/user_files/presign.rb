module Api
  module V2
    module UserFiles
      class Presign
        def self.call(file_type:, user_id:, size:, timeplay:)
          new(file_type: file_type, user_id: user_id, size: size, timeplay: timeplay).call
        end

        def initialize(file_type:, user_id:, size:, timeplay:)
          @file_type = file_type
          @user_id = user_id
          @size = size
          @timeplay = timeplay
        end

        def call
          presigned = ::Api::V2::AmazonWebServices::UploadFileS3.new(@file_type, @user_id, @size, @timeplay).call
          presigned_response = JSON.parse(presigned)
          if presigned_response["status"] == 500
            return ::Api::V2::Result.internal_error(message: presigned_response["message"])
          end

          ::Api::V2::Result.ok(data: presigned_response["data"]) if presigned_response["status"] == 200
        end
      end
    end
  end
end
