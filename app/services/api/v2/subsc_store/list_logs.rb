module Api
  module V2
    module SubscStore
      class ListLogs
        def self.call(action:, chatbot:, params:)
          new(chatbot: chatbot, params: params).public_send(action)
        end

        def initialize(chatbot:, params:)
          @chatbot = chatbot
          @params = params
        end

        def index
          logs = SubscStoreApiLog.for_chatbot(@chatbot.id).newest_first
          logs = logs.where(api_action: @params[:api_action]) if @params[:api_action].present?
          logs = logs.where(offer_kind: @params[:offer_kind]) if @params[:offer_kind].present?
          if @params.key?(:success) && @params[:success].present?
            logs = logs.where(success: ActiveModel::Type::Boolean.new.cast(@params[:success]))
          end
          logs = logs.where("DATE(created_at) >= ?", @params[:start_date].to_date) if @params[:start_date].present?
          logs = logs.where("DATE(created_at) <= ?", @params[:end_date].to_date) if @params[:end_date].present?

          total = logs.count
          page_logs = logs.page(@params[:page]).per(25)
          scenario_names = Scenario.where(id: page_logs.map(&:scenario_id).uniq).pluck(:id, :name).to_h
          ::Api::V2::Result.ok(
            data: page_logs.map { |row| list_json(row, scenario_names) },
            total: total
          )
        end

        def show
          row = SubscStoreApiLog.for_chatbot(@chatbot.id).find_by(id: @params[:id])
          return ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.not_found_2")) if row.blank?

          scenario_name = Scenario.where(id: row.scenario_id).pick(:name)
          ::Api::V2::Result.ok(data: detail_json(row, scenario_name))
        end

        private

        def list_json(row, scenario_names)
          {
            id: row.id,
            created_at: row.created_at,
            api_action: row.api_action,
            offer_kind: row.offer_kind,
            success: row.success,
            used_mock: row.used_mock,
            scenario_id: row.scenario_id,
            scenario_name: scenario_names[row.scenario_id],
            user_input_id: row.user_input_id,
            error_message: row.error_message
          }
        end

        def detail_json(row, scenario_name)
          list_json(row, { row.scenario_id => scenario_name }).merge(
            http_method: row.http_method,
            path: row.path,
            http_status: row.http_status,
            request_body: row.request_json,
            response_body: row.response_json
          )
        end
      end
    end
  end
end
