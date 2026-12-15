module Api
  module V2
    module Analytics
      class ScenarioCountShow
        def self.call(scenario_id:, begin_date:, end_date:)
          new(scenario_id: scenario_id, begin_date: begin_date, end_date: end_date).call
        end

        def initialize(scenario_id:, begin_date:, end_date:)
          @scenario_id = scenario_id
          @begin_date = begin_date
          @end_date = end_date
        end

        def call
          scenario = Scenario.includes(:analytic_scenarios).find_by(id: @scenario_id)
          return ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_scenario")) if scenario.blank?

          begin_date = @begin_date.to_date
          end_date = @end_date.to_date
          query = { created_at_lteq: end_date.end_of_day, created_at_gteq: begin_date.beginning_of_day }
          analytic_scenarios = scenario.analytic_scenarios.ransack(query).result
          list_scenario_pages = ScenarioPage.where(scenario: scenario).ransack(query).result
          urls = list_scenario_pages.group(:url).pluck(:url)
          scenario_pages = urls.map do |url|
            num_of_cv = list_scenario_pages.select("count(*) as num_of_cv_count").num_of_cv.where(url: url)
            num_of_start = list_scenario_pages.select("count(*) as num_of_start_count").num_of_start.where(url: url)
            { url: url, num_of_cv: num_of_cv[0].num_of_cv_count, num_of_start: num_of_start[0].num_of_start_count }
          end
          ::Api::V2::Result.ok(
            scenario: scenario,
            analytic_scenarios: analytic_scenarios,
            scenario_pages: scenario_pages
          )
        end
      end
    end
  end
end
