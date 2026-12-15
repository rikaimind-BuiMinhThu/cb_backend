module Api
  module V2
    module Analytics
      class ScenarioCountDownload
        def self.call(scenario_id:, begin_date:, end_date:)
          new(scenario_id: scenario_id, begin_date: begin_date, end_date: end_date).call
        end

        def initialize(scenario_id:, begin_date:, end_date:)
          @scenario_id = scenario_id
          @begin_date = begin_date
          @end_date = end_date
        end

        def call
          scenario = Scenario.find_by(id: @scenario_id)
          return ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_scenario")) if scenario.blank?

          begin_date = @begin_date.to_date
          end_date = @end_date.to_date
          query = { created_at_lteq: end_date.end_of_day, created_at_gteq: begin_date.beginning_of_day }
          analytic_scenarios = scenario.analytic_scenarios.ransack(query).result
                                       .group("DATE_FORMAT(created_at, '%d/%m/%Y')")
                                       .select(count_query)
          date_arr = create_date_arr(begin_date, end_date)
          analytic_scenarios.each do |date_hash|
            AnalyticScenario.type_of_analytics.each_key do |key|
              count_key = "#{key}_count".to_sym
              date_arr.each do |row|
                row[count_key] = date_hash[count_key] if row[:log_date] == date_hash.log_date
              end
            end
          end
          ::Api::V2::Result.ok(data: date_arr)
        end

        private

        def create_date_arr(start_date, end_date)
          (start_date..end_date).map do |datee|
            date_hash = { log_date: datee.strftime("%d/%m/%Y") }
            AnalyticScenario.type_of_analytics.each_key { |key| date_hash["#{key}_count".to_sym] = 0 }
            date_hash
          end
        end

        def count_query
          query = "DATE_FORMAT(created_at, '%d/%m/%Y') as log_date,"
          AnalyticScenario.type_of_analytics.each do |key, value|
            query += "COUNT(CASE WHEN type_of_analytic = #{value} THEN 1 END) AS #{key}_count,"
          end
          query[0...-1]
        end
      end
    end
  end
end
