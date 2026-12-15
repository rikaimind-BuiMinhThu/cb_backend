module Api
  module V2
    module HotTemplates
      class Save
        def self.create(template_attributes:)
          ActiveRecord::Base.transaction do
            HotTemplate.create!(template_attributes)
          end
          ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success_2"))
        rescue StandardError => error
          log_error("create", error)
          ::Api::V2::Result.unprocessable(message: error.to_s)
        end

        def self.update(hot_template:, template_attributes:)
          ActiveRecord::Base.transaction do
            hot_template.update!(template_attributes)
          end
          ::Api::V2::Result.ok(data: hot_template)
        rescue StandardError => error
          log_error("update", error, hot_template_id: hot_template.id)
          ::Api::V2::Result.unprocessable(message: error.to_s)
        end

        def self.log_error(action, error, hot_template_id: nil)
          Rails.logger.error(
            "[::Api::V2::HotTemplates::Save##{action}] hot_template_id=#{hot_template_id} error=#{error.class}: #{error.message}"
          )
          Array(error.backtrace).each { |line| Rails.logger.error(line) }
        end
      end
    end
  end
end
