module Api
  module V2
    module Shopify
      class Webhook
        def self.call(params:, raw_body:)
          new(params: params, raw_body: raw_body).call
        end

        def initialize(params:, raw_body:)
          @params = params
          @raw_body = raw_body
        end

        def call
          data = JSON.parse(@raw_body)
          cart_token = "gid://shopify/Cart/#{@params['cart_token']}"
          Rails.logger.info "Received Shopify order webhook: #{data.inspect}"
          cart_system = CartSystem.where('cart_token LIKE ?', "%#{cart_token}%").first
          Rails.logger.info "Cart system: #{cart_system.inspect}"

          if cart_system
            user = User.find_by_id(cart_system.user_id)
            scenario_user_response = ScenarioUserResponse.find_by_user_input_id(cart_system.uid)

            begin
              Order.create!(
                client_id: user.client_id,
                scenario_id: scenario_user_response.scenario_id,
                user_input_id: cart_system.uid,
                bot_type: 'web'
              )
            rescue ActiveRecord::RecordNotUnique
              # Unique (client, scenario, user) — Shopify webhook redelivery safe.
            end
            payment_system = PaymentSystem.find_by_name("Shopify Payment")
            cart_payment_system = CartPaymentSystem.find_by_user_id(cart_system.user_id)

            if cart_payment_system
              cart_payment_system.cart_system_ids += [cart_system.id]
              cart_payment_system.save
              ShopifyOrder.create(cart_payment_system_id: cart_payment_system.id, order_id: @params["id"], data: data.inspect)
            else
              new_cart_payment_system = CartPaymentSystem.new(user_id: cart_system.user_id, payment_system_id: payment_system.id)
              new_cart_payment_system.cart_system_ids += [cart_system.id]
              new_cart_payment_system.save
              ShopifyOrder.create(cart_payment_system_id: new_cart_payment_system.id, order_id: @params["id"], data: data.inspect)
            end

            scenario = Scenario.find_by(id: scenario_user_response.scenario_id)
            client_user_agent = data["client_details"]["user_agent"]
            AnalyticScenario.create!(type_of_analytic: detect_device(client_user_agent), scenario: scenario)
          end

          ::Api::V2::Result.ok({ message: I18n.t("api.v2.messages.received_shopify_webhook") })
        end

        private

        def detect_device(user_agent)
          case user_agent
          when /Mobile|Android|iPhone|iPod/i
            "smartphone_conversion"
          when /iPad|Tablet/i
            "tablet_conversion"
          else
            "pc_conversion"
          end
        end
      end
    end
  end
end