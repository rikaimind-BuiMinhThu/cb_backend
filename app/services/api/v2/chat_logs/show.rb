module Api
  module V2
    module ChatLogs
      class Show
        def self.call(sc_id:, user_id:, start_date: nil, end_date: nil)
          new(sc_id: sc_id, user_id: user_id, start_date: start_date, end_date: end_date).call
        end

        def initialize(sc_id:, user_id:, start_date: nil, end_date: nil)
          @sc_id = sc_id
          @user_id = user_id
          @start_date = start_date
          @end_date = end_date
        end

        def call
          if @sc_id.blank? || @user_id.blank?
            return ::Api::V2::Result.bad_request(message: I18n.t("api.v2.messages.missing_scenario_id_or_user_id"))
          end

          scenario_user_responses = ScenarioUserResponse
            .where(scenario_id: @sc_id, user_input_id: @user_id)
            .order("created_at ASC")

          if @start_date.present?
            scenario_user_responses = scenario_user_responses.where(
              "DATE(created_at) >= ?", @start_date.to_date
            )
          end
          if @end_date.present?
            scenario_user_responses = scenario_user_responses.where(
              "DATE(created_at) <= ?", @end_date.to_date
            )
          end

          ::Api::V2::Result.ok(
            conversations: scenario_user_responses,
            tracking: tracking_payload
          )
        rescue StandardError => e
          Rails.logger.error(
            "::Api::V2::ChatLogs::Show failed sc_id=#{@sc_id} user_id=#{@user_id} error=#{e.class}: #{e.message}"
          )
          ::Api::V2::Result.unprocessable(message: e.message)
        end

        private

        def tracking_payload
          row = ScenarioUser.find_by(scenario_id: @sc_id, user_input_id: @user_id)
          return nil unless row

          {
            device: row.device,
            ip_address: row.ip_address,
            user_agent: row.user_agent,
            browser: row.browser,
            country: row.country,
            city: row.city,
            referer: row.referer,
            page_url: row.page_url
          }
        end
      end
    end
  end
end
