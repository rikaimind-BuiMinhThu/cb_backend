module Api
  module V2
    module InstagramUsers
      class ConversionStats
        CHANNELS = {
          dm: :dm,
          story: :story_comment,
          live: :live_comment
        }.freeze

        def self.call(current_user:, begin_date:, end_date:)
          new(current_user: current_user, begin_date: begin_date, end_date: end_date).call
        end

        def initialize(current_user:, begin_date:, end_date:)
          @current_user = current_user
          @begin_date = begin_date
          @end_date = end_date
        end

        def call
          instagram_users = InstagramUser.where(instagram_account: @current_user.instagram_account)
          parsed_begin, parsed_end = parse_date_range
          if parsed_begin.present? && parsed_end.present?
            instagram_users = instagram_users.where(created_at: parsed_begin.beginning_of_day..parsed_end.end_of_day)
          end
          CHANNELS.each_with_object({}) do |(key, channel_scope), stats|
            channel_users = instagram_users.public_send(channel_scope)
            user_ids = channel_users.pluck(:id)
            message_scope = ChatbotUsage.where(instagram_user_id: user_ids)
            conversion_scope = Conversion.where(instagram_user_id: user_ids)
            if parsed_begin.present? && parsed_end.present?
              message_scope = message_scope.search_by_begin_date_and_end_date(parsed_begin, parsed_end)
              conversion_scope = conversion_scope.search_by_begin_date_and_end_date(parsed_begin, parsed_end)
            end
            stats[user_count_key(key)] = channel_users.count
            stats[message_count_key(key)] = message_scope.count
            stats[conversion_count_key(key)] = conversion_scope.count
          end
        end

        private

        def parse_date_range
          return [nil, nil] if @begin_date.blank? || @end_date.blank?

          [@begin_date.to_date, @end_date.to_date]
        end

        def user_count_key(key)
          "#{key}_instagram_user_count".to_sym
        end

        def message_count_key(key)
          "#{key}_instagram_message_count".to_sym
        end

        def conversion_count_key(key)
          "#{key}_conversion_count".to_sym
        end
      end
    end
  end
end
