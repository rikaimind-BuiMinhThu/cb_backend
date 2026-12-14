module Api
  module V2
    class Result
      attr_reader :body, :status

      def initialize(body:, status: :ok)
        @body = body
        @status = status
      end

      def success?
        status.to_sym.in?(%i[ok created no_content])
      end

      def self.ok(body = :__unset__, **kwargs)
        new(body: compose_body(body, kwargs), status: :ok)
      end

      def self.created(body = :__unset__, **kwargs)
        new(body: compose_body(body, kwargs), status: :created)
      end

      def self.no_content
        new(body: nil, status: :no_content)
      end

      def self.forbidden(message: I18n.t("api.v2.messages.no_permission"))
        new(body: { message: message }, status: :forbidden)
      end

      def self.not_found(message: I18n.t("api.v2.messages.not_found"))
        new(body: { message: message }, status: :not_found)
      end

      def self.bad_request(message:)
        new(body: { message: message }, status: :bad_request)
      end

      def self.unauthorized(message:)
        new(body: { message: message }, status: :unauthorized)
      end

      def self.internal_error(message:)
        new(body: { message: message }, status: :internal_server_error)
      end

      def self.compose_body(body, kwargs)
        if kwargs.any?
          return body.merge(kwargs) if body.is_a?(Hash)

          return kwargs
        end
        return {} if body == :__unset__

        body
      end
      private_class_method :compose_body

      def self.unprocessable(message: nil, errors: nil)
        body = {}
        body[:message] = message if message.present?
        body[:errors] = errors if errors.present?
        body[:message] ||= I18n.t("api.v2.messages.unprocessable_entity")
        new(body: body, status: :unprocessable_entity)
      end
    end
  end
end
