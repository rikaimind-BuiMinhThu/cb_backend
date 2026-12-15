module Api
  module V2
    module ChatLogs
      class Statistic
        def self.call(params:)
          new(params: params).call
        end

        def initialize(params:)
          @params = params
        end

        def call
          if @params[:sc_id].present?
            return single_scenario_statistic
          end

          if @params[:bot_id].present?
            return bot_scenarios_statistic
          end

          ::Api::V2::Result.new(
            body: {
              message: I18n.t("api.v2.messages.missing_scenario_id_or_bot_id"),
              statistic: [],
              overall: {}
            },
            status: :unprocessable_entity
          )
        rescue StandardError => e
          Rails.logger.error("[::Api::V2::ChatLogs::Statistic#call] #{e.class}: #{e.message}")
          ::Api::V2::Result.new(
            body: {
              message: e.message,
              statistic: [],
              overall: {}
            },
            status: :unprocessable_entity
          )
        end

        private

        def single_scenario_statistic
          statistic_instance = ::Api::V2::ScenarioUserResponses::Statistic.new(
            scenario_id: @params[:sc_id],
            start_date: @params[:start_date],
            end_date: @params[:end_date]
          )

          statistics = statistic_instance.stats
          overall = statistic_instance.overall

          ::Api::V2::Result.ok(statistic: statistics, overall: overall)
        end

        def bot_scenarios_statistic
          scenarios = Scenario.where(chatbot_id: @params[:bot_id])

          if scenarios.blank?
            return ::Api::V2::Result.ok({
              statistic: [],
              overall: {
                entry_count: 0,
                form_completed_count: 0,
                form_completion_rate: 0.0,
                pgs_cv_count: 0,
                pgs_cv_entry_rate: 0.0,
                impression_count: 0
              }
            })
          end

          aggregated_stats_by_msg = {}
          total_entry_count = 0
          total_form_completed_count = 0
          total_pgs_cv_count = 0
          total_impression_count = 0

          scenarios.each do |scenario|
            statistic_instance = ::Api::V2::ScenarioUserResponses::Statistic.new(
              scenario_id: scenario.id,
              start_date: @params[:start_date],
              end_date: @params[:end_date]
            )

            scenario_stats = statistic_instance.stats || []
            scenario_overall = statistic_instance.overall || {}

            scenario_stats.each do |row|
              msg_id = row["msg_id"] || row[:msg_id]
              next if msg_id.nil?

              aggregated_stats_by_msg[msg_id] ||= {
                "msg_id" => msg_id,
                "appear_count" => 0,
                "error_count" => 0,
                "complete_count" => 0,
                "retry_count" => 0
              }

              agg = aggregated_stats_by_msg[msg_id]

              appear_count = row["appear_count"] || row[:appear_count] || 0
              error_count = row["error_count"] || row[:error_count] || 0
              complete_count = row["complete_count"] || row[:complete_count] || 0
              retry_count = row["retry_count"] || row[:retry_count] || 0

              agg["appear_count"] += appear_count
              agg["error_count"] += error_count
              agg["complete_count"] += complete_count
              agg["retry_count"] += retry_count
            end

            entry_count = scenario_overall["entry_count"] || scenario_overall[:entry_count] || 0
            form_completed_count = scenario_overall["form_completed_count"] || scenario_overall[:form_completed_count] || 0
            pgs_cv_count = scenario_overall["pgs_cv_count"] || scenario_overall[:pgs_cv_count] || 0
            impression_count = scenario_overall["impression_count"] || scenario_overall[:impression_count] || 0

            total_entry_count += entry_count
            total_form_completed_count += form_completed_count
            total_pgs_cv_count += pgs_cv_count
            total_impression_count += impression_count
          end

          statistics = aggregated_stats_by_msg.values.map do |row|
            appear_count = row["appear_count"]
            complete_count = row["complete_count"]
            completion_rate = appear_count > 0 ? ((complete_count.to_f / appear_count) * 100).round(2) : 0.0

            row.merge("completion_rate" => completion_rate)
          end

          overall = {
            entry_count: total_entry_count,
            form_completed_count: total_form_completed_count,
            form_completion_rate: total_entry_count > 0 ? ((total_form_completed_count.to_f / total_entry_count) * 100).round(2) : 0.0,
            pgs_cv_count: total_pgs_cv_count,
            pgs_cv_entry_rate: total_entry_count > 0 ? ((total_pgs_cv_count.to_f / total_entry_count) * 100).round(2) : 0.0,
            impression_count: total_impression_count
          }

          ::Api::V2::Result.ok(statistic: statistics, overall: overall)
        end
      end
    end
  end
end