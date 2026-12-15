module Api
  module V2
    module SubscStore
      module Orders
      class Query
        def self.index(chatbot:, filters:)
          new(chatbot: chatbot, filters: filters).index
        end

        def self.show(chatbot:, order_id:)
          new(chatbot: chatbot, filters: {}).show(order_id)
        end

        def initialize(chatbot:, filters:)
          @chatbot = chatbot
          @filters = filters
        end

        def index
          scenario_ids = Scenario.where(chatbot_id: @chatbot.id).pluck(:id)
          orders = Order.where(scenario_id: scenario_ids).order(created_at: :desc)
          if @filters[:start_date].present?
            orders = orders.where("DATE(created_at) >= ?", @filters[:start_date].to_date)
          end
          if @filters[:end_date].present?
            orders = orders.where("DATE(created_at) <= ?", @filters[:end_date].to_date)
          end

          logs_by_key = logs_grouped_for(orders)
          filtered = orders.select { |order| match_filters?(order, logs_by_key[order_key(order)]) }
          total = filtered.size
          page = [@filters[:page].to_i, 1].max
          page_orders = filtered.slice((page - 1) * 25, 25) || []
          scenario_names = Scenario.where(id: page_orders.map(&:scenario_id).uniq).pluck(:id, :name).to_h
          ::Api::V2::Result.ok(
            data: page_orders.map { |order| list_json(order, scenario_names, logs_by_key[order_key(order)]) },
            total: total
          )
        end

        def show(order_id)
          scenario_ids = Scenario.where(chatbot_id: @chatbot.id).pluck(:id)
          order = Order.where(scenario_id: scenario_ids).find_by(id: order_id)
          return ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.not_found_2")) if order.blank?

          logs = SubscStoreApiLog.for_chatbot(@chatbot.id)
                                  .where(scenario_id: order.scenario_id, user_input_id: order.user_input_id)
                                  .order(created_at: :asc)
          scenario_name = Scenario.where(id: order.scenario_id).pick(:name)
          ::Api::V2::Result.ok(data: detail_json(order, scenario_name, logs))
        end

        private

        def order_key(order)
          [order.scenario_id, order.user_input_id]
        end

        def logs_grouped_for(orders)
          keys = orders.map { |order| order_key(order) }.uniq
          return {} if keys.empty?

          scenario_ids = keys.map(&:first).uniq
          user_ids = keys.map(&:last).uniq
          SubscStoreApiLog.for_chatbot(@chatbot.id)
                          .where(scenario_id: scenario_ids, user_input_id: user_ids)
                          .order(created_at: :asc)
                          .group_by { |log| [log.scenario_id, log.user_input_id] }
        end

        def match_filters?(order, logs)
          logs ||= []
          if @filters.key?(:success) && @filters[:success].present?
            wanted = ActiveModel::Type::Boolean.new.cast(@filters[:success])
            return false unless order_success(order, logs) == wanted
          end
          if @filters[:offer_kind].present?
            return false unless logs.any? { |log| log.offer_kind == @filters[:offer_kind] }
          end
          true
        end

        def order_success(order, logs)
          create_log = logs.reverse.find { |log| log.api_action == "create_order" }
          return create_log.success if create_log
          return true if order.external_order_id.present?

          nil
        end

        def list_json(order, scenario_names, logs)
          logs ||= []
          {
            id: order.id,
            created_at: order.created_at,
            updated_at: order.updated_at,
            scenario_id: order.scenario_id,
            scenario_name: scenario_names[order.scenario_id],
            user_input_id: order.user_input_id,
            external_order_id: order.external_order_id,
            external_order_uid: order.external_order_uid,
            success: order_success(order, logs),
            used_mock: logs.any?(&:used_mock),
            offer_kinds: logs.map(&:offer_kind).uniq
          }
        end

        def detail_json(order, scenario_name, logs)
          list_json(order, { order.scenario_id => scenario_name }, logs).merge(
            api_logs: logs.map { |log| api_log_json(log) }
          )
        end

        def api_log_json(log)
          {
            id: log.id,
            created_at: log.created_at,
            api_action: log.api_action,
            offer_kind: log.offer_kind,
            success: log.success,
            used_mock: log.used_mock,
            http_method: log.http_method,
            path: log.path,
            http_status: log.http_status,
            error_message: log.error_message,
            request_body: log.request_json,
            response_body: log.response_json
          }
        end
      end
      end
    end
  end
end
