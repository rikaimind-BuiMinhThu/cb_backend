module Api
  module V2
    class Result
      attr_reader :body, :status

      def initialize(body:, status: :ok)
        @body = body
        @status = status
      end

      def self.ok(body, status: :ok)
        new(body: body, status: status)
      end

      def self.unprocessable(body)
        new(body: body, status: :unprocessable_entity)
      end

      def self.forbidden(body)
        new(body: body, status: :forbidden)
      end
    end
  end
end
