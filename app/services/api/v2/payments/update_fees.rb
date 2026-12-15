module Api
  module V2
    module Payments
      class UpdateFees
        def self.call(action:, current_user:, params:, attributes: nil)
          new(current_user: current_user, params: params, attributes: attributes).public_send(action)
        end

        def initialize(current_user:, params:, attributes: nil)
          @current_user = current_user
          @params = params
          @attributes = attributes
        end

        def show
          chatbot, error = find_chatbot(false)
          return error if error

          ::Api::V2::Result.ok(data: show_payload(chatbot))
        end

        def update_consumption_tax
          chatbot, error = find_chatbot(true)
          return error if error

          if chatbot.update(@attributes)
            ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success"))
          else
            ::Api::V2::Result.unprocessable(
              message: chatbot.errors.full_messages.join(", "),
              errors: chatbot.errors.full_messages
            )
          end
        end

        def update_specify_payment_gateway
          replace_variables(
            association: :specify_payment_variables,
            param_key: :specify_payment_gateway,
            builder: lambda { |variable|
              row = SpecifyPaymentVariable.new(permit_row(variable, :variable_value, :payment_gateway_id))
              row
            }
          )
        end

        def update_settlement_fee
          replace_variables(
            association: :settlement_fee_variables,
            param_key: :settlement_fee,
            builder: lambda { |variable|
              SettlementFeeVariable.new(permit_row(variable, :variable_value, :commission))
            }
          )
        end

        def update_shipping_fee
          replace_variables(
            association: :shipping_fee_variables,
            param_key: :shipping_fee,
            builder: lambda { |variable|
              ShippingFeeVariable.new(permit_row(variable, :prefecture_id, :amount))
            }
          )
        end

        def update_np_deferred_payment
          chatbot, error = find_chatbot(true)
          return error if error

          ActiveRecord::Base.transaction do
            chatbot.np_value_settlements.each(&:destroy!)
            chatbot.update!(@attributes)
          end
          ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success"))
        rescue StandardError => error
          log_error("update_np_deferred_payment", error)
          ::Api::V2::Result.unprocessable(message: error.to_s)
        end

        private

        def replace_variables(association:, param_key:, builder:)
          chatbot, error = find_chatbot(true)
          return error if error

          ActiveRecord::Base.transaction do
            chatbot.public_send(association).each(&:destroy!)
            chatbot.update!(@attributes)
            @params[param_key][:variables].each do |variable|
              row = builder.call(variable)
              row.chatbot = chatbot
              row.save!
            end
          end
          ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success_3"))
        rescue StandardError => error
          log_error(association.to_s, error)
          ::Api::V2::Result.unprocessable(message: error.to_s)
        end

        def find_chatbot(editor_permission)
          unless @current_user.admin_deel? || @current_user.admin_client?
            return [nil, ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.no_permission"))]
          end

          chatbot = Chatbot.includes(
            :specify_payment_variable,
            { specify_payment_variables: :payment_gateway },
            :settlement_fee_variable,
            :settlement_fee_variables,
            :shipping_fee_variable,
            :shipping_fee_variables,
            :np_value_settlements
          ).find_by(id: @params[:id])
          return [nil, ::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_chatbot"))] if chatbot.blank?

          chatbot_roles = [:bot_admin, :editor]
          chatbot_roles.push(:reader) if editor_permission.blank?
          if @current_user.admin_client? && chatbot.user_chatbots.where(role: chatbot_roles).pluck(:user_id).exclude?(@current_user.id)
            return [nil, ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.no_permission"))]
          end

          [chatbot, nil]
        end

        def permit_row(variable, *keys)
          variable.permit(*keys)
        end

        def show_payload(chatbot)
          shipping_fees = chatbot.shipping_fee_variables.to_a
          {
            id: chatbot.id,
            include_tax: chatbot.include_tax,
            sale_tax_rate: chatbot.sale_tax_rate,
            calculate_one_yen: chatbot.calculate_one_yen,
            can_specify_payment: chatbot.can_specify_payment,
            specify_payment_variable: {
              id: chatbot.specify_payment_variable&.id,
              variable_name: chatbot.specify_payment_variable&.variable_name
            },
            specify_payment_variables: chatbot.specify_payment_variables.map do |row|
              {
                variable_value: row.variable_value,
                payment_gateway_id: row.payment_gateway_id,
                payment_gateway_name: row.payment_gateway.gateway_name
              }
            end,
            need_paid_settlement_fee: chatbot.need_paid_settlement_fee,
            settlement_fee_variable: {
              id: chatbot.settlement_fee_variable&.id,
              variable_name: chatbot.settlement_fee_variable&.variable_name
            },
            settlement_fee_variables: chatbot.settlement_fee_variables.map do |row|
              { variable_value: row.variable_value, commission: row.commission }
            end,
            need_paid_shipping_fee: chatbot.need_paid_shipping_fee,
            shipping_fee_variable: {
              id: chatbot.shipping_fee_variable&.id,
              variable_name: chatbot.shipping_fee_variable&.variable_name
            },
            shipping_fee_variables: Prefecture.all.map do |prefecture|
              match = shipping_fees.find { |row| row.prefecture_id == prefecture.id }
              {
                prefecture_id: prefecture.id,
                prefecture_name: prefecture.name,
                value: match&.amount || 0
              }
            end,
            need_np_deferred_payment: chatbot.need_np_deferred_payment,
            np_invoice_included: chatbot.np_invoice_included,
            np_maximum_amount: chatbot.np_maximum_amount,
            np_value_settlements: chatbot.np_value_settlements.map do |row|
              {
                np_settlement_min_value: row.np_settlement_min_value,
                np_settlement_max_value: row.np_settlement_max_value,
                np_settlement_fee_value: row.np_settlement_fee_value
              }
            end
          }
        end

        def log_error(action_name, error)
          Rails.logger.error("[::Api::V2::Payments::UpdateFees##{action_name}] #{error.class}: #{error.message}")
          Array(error.backtrace).each { |line| Rails.logger.error(line) }
        end
      end
    end
  end
end
