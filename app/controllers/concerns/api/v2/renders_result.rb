module Api
  module V2
    module RendersResult
      extend ActiveSupport::Concern

      private

      def render_result(result)
        return head(result.status) if result.body.nil?

        render json: result.body, status: result.status
      end
    end
  end
end
