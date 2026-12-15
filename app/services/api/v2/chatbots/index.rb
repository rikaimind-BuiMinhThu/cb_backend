module Api
  module V2
    module Chatbots
      class Index
        def self.call(current_user:, name:, status:, page:)
          new(current_user: current_user, name: name, status: status, page: page).call
        end

        def initialize(current_user:, name:, status:, page:)
          @current_user = current_user
          @name = name
          @status = status
          @page = page
        end

        def call
          chatbots = if @current_user.admin_deel?
            Chatbot.joins(:user)
                   .joins("LEFT JOIN clients ON clients.id = users.client_id")
                   .select("chatbots.*, users.full_name as owner_name, clients.name as client_name")
          else
            Chatbot.joins(:user, :user_chatbots)
                   .joins("LEFT JOIN clients ON clients.id = users.client_id")
                   .where(user_chatbots: { user_id: @current_user.id })
                   .select("chatbots.*, user_chatbots.role as my_authority, users.full_name as owner_name, clients.name as client_name")
          end
          query = {}
          query[:bot_name_cont] = @name if @name.present?
          if @status.present? && (@status == "on" || @status == "off")
            query[:status_eq] = (@status == "on") ? 1 : 0
          end
          chatbots = chatbots.ransack(query).result(distinct: true)
          total = chatbots.length
          chatbots = chatbots.page(@page).per(10)
          unless @current_user.admin_deel?
            chatbots.each do |chatbot|
              chatbot.status = chatbot.status == 0 ? "off" : "on"
            end
          end
          ::Api::V2::Result.ok(data: chatbots, total: total)
        end
      end
    end
  end
end
