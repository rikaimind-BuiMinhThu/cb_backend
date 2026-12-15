module Api
  module V2
    module Analytics
      class UserCounts
        def self.call(current_user:, begin_date:, end_date:)
          new(current_user: current_user, begin_date: begin_date, end_date: end_date).call
        end

        def initialize(current_user:, begin_date:, end_date:)
          @current_user = current_user
          @begin_date = begin_date
          @end_date = end_date
        end

        def call
          unless %w[admin_deel admin_client].include?(@current_user.role)
            return ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.no_permission"))
          end
          return ::Api::V2::Result.bad_request(message: I18n.t("api.v2.messages.missing_begin_date")) if @begin_date.blank?
          return ::Api::V2::Result.bad_request(message: I18n.t("api.v2.messages.missing_end_date")) if @end_date.blank?

          begin_date = @begin_date.to_date
          end_date = @end_date.to_date
          query = { created_at_lteq: end_date.end_of_day, created_at_gteq: begin_date.beginning_of_day }
          query[:client_id_eq] = @current_user.client_id if @current_user.admin_client?
          user_counts = User.ransack(query).result
                            .group("DATE_FORMAT(created_at, '%d/%m/%Y')")
                            .select("DATE_FORMAT(created_at, '%d/%m/%Y') as log_date, count(*) as user_count")
          date_arr = (begin_date..end_date).map { |datee| { log_date: datee.strftime("%d/%m/%Y"), user_count: 0 } }
          user_counts.each do |date_hash|
            date_arr.each { |row| row[:user_count] = date_hash.user_count if row[:log_date] == date_hash.log_date }
          end
          ::Api::V2::Result.ok(user_counts: date_arr)
        end
      end
    end
  end
end
