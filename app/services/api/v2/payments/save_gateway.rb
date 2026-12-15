module Api
  module V2
    module Payments
      class SaveGateway
        RETURN_FIELDS = [
          :id, :gateway_name, :payment_agency, :mode, :shop_id,
          :merchant_code, :sp_code, :terminal_id, :client_ip, :store_id, :user_id, :is_default,
          :token_js_url, :ipcode
        ].freeze

        def self.call(action:, current_user:, params:, payment_params: nil)
          new(current_user: current_user, params: params, payment_params: payment_params).public_send(action)
        end

        def initialize(current_user:, params:, payment_params: nil)
          @current_user = current_user
          @params = params
          @payment_params = payment_params
        end

        def index
          payment_gateways = PaymentGateway.select(RETURN_FIELDS).where(user_id: @current_user.id)
          total = payment_gateways.length
          payment_gateways = payment_gateways.page(@params[:page]) if @params[:page].to_s != "all"
          ::Api::V2::Result.ok(data: payment_gateways, total: total)
        end

        def show
          payment = find_payment
          return payment if payment.is_a?(::Api::V2::Result)

          ::Api::V2::Result.ok(data: payment)
        end

        def create
          return ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.no_permission")) unless admin_role?

          payment = PaymentGateway.new(@payment_params)
          payment.user = @current_user
          if payment.zeus?
            payment.is_default = :no
          elsif @current_user.payment_gateways.charge_gateways.is_default_yes.blank?
            payment.is_default = :yes
          end
          return ::Api::V2::Result.ok(data: payment) if payment.save

          validation_error(payment)
        end

        def update
          payment = find_payment
          return payment if payment.is_a?(::Api::V2::Result)

          ActiveRecord::Base.transaction do
            if @payment_params[:is_default] == "yes"
              @current_user.payment_gateways.where.not(id: payment.id).each do |payment_gateway|
                payment_gateway.update!(is_default: :no)
              end
            end
            payment.update!(@payment_params)
          end
          ::Api::V2::Result.ok(data: payment)
        rescue StandardError => error
          log_error("update", error)
          ::Api::V2::Result.unprocessable(message: error.message)
        end

        def destroy
          payment = find_payment
          return payment if payment.is_a?(::Api::V2::Result)

          ActiveRecord::Base.transaction do
            payment.destroy!
            @current_user.payment_gateways.charge_gateways.first&.update(is_default: :yes)
          end
          ::Api::V2::Result.ok(data: payment)
        rescue StandardError => error
          log_error("destroy", error)
          ::Api::V2::Result.unprocessable(message: error.message)
        end

        private

        def find_payment
          return ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.no_permission")) unless admin_role?

          payment = PaymentGateway.select(RETURN_FIELDS).find_by(id: @params[:id])
          if payment.blank? || payment.user != @current_user
            return ::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.no_permission"))
          end

          payment
        end

        def admin_role?
          @current_user.admin_deel? || @current_user.admin_client?
        end

        def validation_error(payment)
          ::Api::V2::Result.new(
            body: {
              message: payment.errors.full_messages.join(", "),
              messages: payment.errors.full_messages,
              errors: payment.errors.full_messages
            },
            status: :unprocessable_entity
          )
        end

        def log_error(action_name, error)
          Rails.logger.error("[::Api::V2::Payments::SaveGateway##{action_name}] #{error.class}: #{error.message}")
        end
      end
    end
  end
end
