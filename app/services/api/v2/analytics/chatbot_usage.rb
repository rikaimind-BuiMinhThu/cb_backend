module Api
  module V2
    module Analytics
      class ChatbotUsage
        def self.call(current_user:, kind:, begin_date:, end_date:, page:, client_name:)
          new(
            current_user: current_user,
            kind: kind,
            begin_date: begin_date,
            end_date: end_date,
            page: page,
            client_name: client_name
          ).call
        end

        def initialize(current_user:, kind:, begin_date:, end_date:, page:, client_name:)
          @current_user = current_user
          @kind = kind
          @begin_date = begin_date
          @end_date = end_date
          @page = page
          @client_name = client_name
        end

        def call
          unless %w[admin_deel admin_client].include?(@current_user.role)
            return ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.no_permission"))
          end
          return ::Api::V2::Result.bad_request(message: I18n.t("api.v2.messages.invalid_parameter")) unless %w[message user live].include?(@kind)
          return ::Api::V2::Result.bad_request(message: I18n.t("api.v2.messages.missing_begin_date")) if @begin_date.blank?
          return ::Api::V2::Result.bad_request(message: I18n.t("api.v2.messages.missing_end_date")) if @end_date.blank?

          begin_date = @begin_date.to_date
          end_date = @end_date.to_date
          @query = { created_at_lteq: end_date.end_of_day, created_at_gteq: begin_date.beginning_of_day }
          @query[:instagram_account_id_eq] = @current_user.instagram_account&.id unless @current_user.admin_deel?
          return live_stats if @kind == "live"

          counts = if @kind == "user"
            InstagramUser.ransack(@query).result
                         .group("DATE_FORMAT(created_at, '%d/%m/%Y')")
                         .select("DATE_FORMAT(created_at, '%d/%m/%Y') as log_date, count(*) as user_count")
          else
            ::ChatbotUsage.ransack(@query).result
                        .where(usage_type: [:dm_received, :post_comment_sent, :story_comment_sent, :live_comment_sent])
                        .group("DATE_FORMAT(created_at, '%d/%m/%Y')")
                        .select("DATE_FORMAT(created_at, '%d/%m/%Y') as log_date, count(*) as message_count")
          end
          date_arr = create_date_arr(begin_date, end_date)
          counts.each do |date_hash|
            date_arr.map do |row|
              if @kind == "user"
                row[:user_count] = (row[:log_date] == date_hash.log_date) ? date_hash.user_count : row[:user_count]
              else
                row[:message_count] = (row[:log_date] == date_hash.log_date) ? date_hash.message_count : row[:message_count]
              end
            end
          end
          ::Api::V2::Result.ok(counts: date_arr)
        end

        private

        def live_stats
          scope = ::ChatbotUsage.live_comment_received.ransack(@query).result
          if @current_user.admin_deel? && @client_name.present?
            scope = scope.joins(instagram_account: { user: :client }).where("clients.name LIKE ?", "%#{@client_name}%")
          end
          total = scope.distinct.count(:media_id)
          media_ids = scope.group(:media_id).page(@page).per(10).pluck(:media_id)
          live_usages = media_ids.map do |media_id|
            chatbot_lives = ::ChatbotUsage.live_comment_received.where(media_id: media_id)
            live_usage = {
              media_start_at: chatbot_lives.where.not(media_start_at: nil).first.media_start_at.strftime("%d/%m/%Y %H:%m:%S"),
              comment_count: chatbot_lives.count,
              user_count: chatbot_lives.pluck(:instagram_user_id).uniq.length,
              comment_lives: chatbot_lives.joins(:instagram_user).select(
                :id, :content, :full_name, "DATE_FORMAT(chatbot_usages.created_at, '%d/%m/%Y %H:%m:%S') as created_at"
              )
            }
            if @current_user.admin_deel?
              live_usage[:client_name] = chatbot_lives.joins(instagram_account: { user: :client }).pick("clients.name")
            end
            live_usage
          end
          ::Api::V2::Result.ok(live_usages: live_usages, total: total)
        end

        def create_date_arr(start_date, end_date)
          count_key = "#{@kind}_count".to_sym
          (start_date..end_date).map do |datee|
            { log_date: datee.strftime("%d/%m/%Y"), count_key => 0 }
          end
        end
      end
    end
  end
end
