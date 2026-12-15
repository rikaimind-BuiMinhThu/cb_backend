module Api
  module V2
    module Clients
      class Index
        def self.call(name: nil, plan: nil, page: nil, conversion_begin_date: nil, conversion_end_date: nil)
          new(
            name: name,
            plan: plan,
            page: page,
            conversion_begin_date: conversion_begin_date,
            conversion_end_date: conversion_end_date
          ).call
        end

        def initialize(name:, plan:, page:, conversion_begin_date:, conversion_end_date:)
          @name = name
          @plan = plan
          @page = page
          @conversion_begin_date = begin
            conversion_begin_date.to_date.beginning_of_day
          rescue StandardError
            nil
          end
          @conversion_end_date = begin
            conversion_end_date.to_date.end_of_day
          rescue StandardError
            nil
          end
        end

        def call
          clients = Client.ransack(name_or_address_cont: @name, plan_eq: @plan).result
          total = clients.size
          status_orders = [
            Client.statuses[:active],
            Client.statuses[:trial],
            Client.statuses[:pause],
            Client.statuses[:ended]
          ]

          date_sql_fragments = []
          date_binds = []
          if @conversion_begin_date.present?
            date_sql_fragments << "AND orders.created_at >= ?"
            date_binds << @conversion_begin_date
          end
          if @conversion_end_date.present?
            date_sql_fragments << "AND orders.created_at <= ?"
            date_binds << @conversion_end_date
          end
          date_sql = date_sql_fragments.join(" ")

          bot_cv_selects = [0, 1, 2, 3].map do |bot_type|
            sql = "(SELECT COUNT(*) FROM orders WHERE orders.client_id = clients.id " \
                  "AND orders.bot_type = #{bot_type} #{date_sql})"
            sanitized = ActiveRecord::Base.send(
              :sanitize_sql_array,
              [sql, *date_binds]
            )
            "#{sanitized} AS bot_cv_#{%w[instagram web line tiktok][bot_type]}"
          end

          clients = clients
            .select(
              :id, :logo_url, :name, :plan, :price, :subscription_start_at,
              :subscription_end_at, :address, :prefecture, :building_name,
              :status, :municipality, :is_instagram, :is_web, :is_line, :is_tiktok,
              :unit_price_instagram, :unit_price_web, :unit_price_line, :unit_price_tiktok,
              *bot_cv_selects
            )
            .order(Arel.sql("field(status, #{status_orders.join(',')})"), created_at: :desc)
            .page(@page)

          ::Api::V2::Result.ok(clients: clients, total: total)
        end
      end
    end
  end
end
