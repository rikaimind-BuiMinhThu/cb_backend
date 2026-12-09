module Api
  module V2
    module SubscStore
      class TestConnection
        def self.call(credentials:, client_id: nil)
          new(credentials: credentials, client_id: client_id).call
        end

        def initialize(credentials:, client_id:)
          @credentials = credentials
          @client_id = client_id
        end

        def call
          if @credentials.blank? || !@credentials.complete?
            return Api::V2::Result.unprocessable(
              message: "ショップURL / クライアントID / クライアントシークレット を入力してください"
            )
          end

          token = ::SubscStore::Auth.new(@credentials).access_token
          if token.present?
            Api::V2::Result.ok(message: "接続に成功しました")
          else
            Api::V2::Result.unprocessable(message: "接続に失敗しました")
          end
        rescue ::SubscStore::Error => error
          Rails.logger.error(
            "[Api::V2::SubscStore::TestConnection] client_id=#{@client_id} error=#{error.class}: #{error.message}"
          )
          Api::V2::Result.unprocessable(message: error.message.presence || "接続に失敗しました")
        rescue StandardError => error
          Rails.logger.error(
            "[Api::V2::SubscStore::TestConnection] client_id=#{@client_id} error=#{error.class}: #{error.message}"
          )
          Api::V2::Result.unprocessable(message: "接続に失敗しました")
        end
      end
    end
  end
end
