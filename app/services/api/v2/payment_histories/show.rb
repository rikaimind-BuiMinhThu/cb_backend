module Api
  module V2
    module PaymentHistories
      class Show
        def self.call(client_id:, page:)
          new(client_id: client_id, page: page).call
        end

        def initialize(client_id:, page:)
          @client_id = client_id
          @page = page
        end

        def call
          client = Client.find_by_id(@client_id)
          payments = PaymentHistory.ransack(client_id_eq: @client_id).result
          total = payments.size
          payments = payments.order("created_at DESC").page(@page).per(20)
          if client&.plan == 4
            payments.each do |payment|
              start_at = Time.zone.parse(payment.start_at.to_s).to_date.to_s
              end_at = Time.zone.parse(payment.end_at.to_s).to_date.to_s
              bot_cv = Order.where(client_id: client.id).where(
                "DATE(created_at) >= ? AND DATE(created_at) <= ?",
                start_at,
                end_at
              )
              payment.price = bot_cv.size * client.price
            end
          end
          ::Api::V2::Result.ok(data: payments, total: total)
        end
      end
    end
  end
end
