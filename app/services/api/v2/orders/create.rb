module Api
  module V2
    module Orders
      class Create
        REPORT_CONVERSION_DEVICES = %w[pc tablet smartphone].freeze

        def self.call(scenario:, client:, params:)
          new(scenario: scenario, client: client, params: params).call
        end

        def initialize(scenario:, client:, params:)
          @scenario = scenario
          @client = client
          @params = params
        end

        def call
          if @client&.lexica?
            payload = ::Api::V2::Lexica::ScenarioOrder.start!(@scenario, @client, @params)
            return nil if payload.nil?

            record_report_conversion if payload.dig(:json, :message) == "queued"
            return lexica_result(payload)
          end

          unless @params[:user_id].present?
            return ::Api::V2::Result.bad_request(message: I18n.t("api.v2.messages.user_id_is_required"))
          end

          if @client&.subsc_store? && @scenario.execution_policy_fukushashiki?
            record_report_conversion
            return ::Api::V2::Result.ok(
              execution_policy: @scenario.execution_policy,
              message: I18n.t("api.v2.messages.skip_automation")
            )
          end
          if @client&.subsc_store? && @scenario.execution_policy_api? && !@scenario.subsc_store_api_ready?
            return ::Api::V2::Result.unprocessable(
              message: I18n.t("api.v2.messages.subsc_store_api_setting_required")
            )
          end

          selenium_result = ScenarioUserResponseSeleniumResult.for_visitor(@scenario.id, @params[:user_id]).first
          if selenium_result.present?
            if @client&.subsc_store? && @scenario.execution_policy_api? && selenium_result.error?
              selenium_result.destroy
              Order.where(scenario_id: @scenario.id, user_input_id: @params[:user_id]).delete_all
            else
              return ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.already_started"))
            end
          end

          ScenarioUserResponseSeleniumResult.create!(
            scenario_id: @scenario.id,
            chatbot_id: @scenario.chatbot_id,
            client_id: @scenario.chatbot&.user&.client_id,
            user_input_id: @params[:user_id],
            last_step_no: 0,
            last_step_description: "",
            start_time: DateTime.now,
            result: :running,
          )
          bot_type = @params[:bot_type]
          if @client.tamago_repeat? || @client.subsc_store? || @client.shopify? || @client.ec_force? || @client.repeat_plus?
            bot_type = "web" if @client.ec_force?
            begin
              Order.create!(
                client_id: @scenario.chatbot&.user&.client_id,
                scenario_id: @scenario.id,
                user_input_id: @params[:user_id],
                bot_type: bot_type,
              )
            rescue ActiveRecord::RecordNotUnique
              # Unique (client, scenario, user) — idempotent on retry.
            end
            if @client.tamago_repeat?
              TamagoScenarioJob.perform_async(@params[:scenario_id], @params[:user_id])
            elsif @client.subsc_store?
              dispatch_subsc_store_order
            elsif @client.shopify?
              ShopifyJob.perform_async(@params[:scenario_id], @params[:user_id])
            elsif @client.ec_force?
              EcForceJob.perform_async(@params[:scenario_id], @params[:user_id])
            elsif @client.repeat_plus?
              RepeatPlusJob.perform_async(@params[:scenario_id], @params[:user_id])
            end
            record_report_conversion unless @client.shopify?
            order = Order.find_by(scenario_id: @scenario.id, user_input_id: @params[:user_id])
            ::Api::V2::Result.ok(
              execution_policy: @scenario.execution_policy,
              upsell_available: @client.subsc_store? && @scenario.execution_policy_api? && @scenario.upsell_available?,
              external_order_id: order&.external_order_id
            )
          else
            ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.not_create_order"))
          end
        rescue ::Api::V2::SubscStore::Error => e
          Rails.logger.error("[::Api::V2::Orders::Create] #{e.class}: #{e.message}")
          ::Api::V2::Result.unprocessable(message: e.message)
        rescue StandardError => e
          Rails.logger.error("[::Api::V2::Orders::Create] #{e.class}: #{e.message}")
          ::Api::V2::Result.unprocessable(message: e.message)
        end

        private

        def lexica_result(payload)
          json = payload[:json]
          status = payload[:status] || :ok
          body = json.is_a?(Hash) ? json.except(:code, "code") : json
          ::Api::V2::Result.new(body: body, status: status)
        end

        def record_report_conversion
          device = @params[:device].to_s
          device = "pc" unless REPORT_CONVERSION_DEVICES.include?(device)
          AnalyticScenario.create!(
            type_of_analytic: "#{device}_conversion",
            scenario: @scenario
          )
        rescue StandardError => e
          Rails.logger.warn(
            "Report conversion count failed scenario_id=#{@scenario&.id} user_id=#{@params[:user_id]} error=#{e.message}"
          )
        end

        def dispatch_subsc_store_order
          if @scenario.execution_policy_api?
            ::Api::V2::SubscStoreApiJob.new.perform(@params[:scenario_id], @params[:user_id], credit_card_params)
            return
          end

          SubscStoreJob.perform_async(@params[:scenario_id], @params[:user_id])
        end

        def credit_card_params
          raw = @params[:credit_card] || @params[:credit_card_token] || {}
          raw = raw.to_unsafe_h if raw.respond_to?(:to_unsafe_h)
          raw = {} unless raw.is_a?(Hash)
          raw.stringify_keys.slice("token_key", "masked_card_number", "brand", "expire_month", "expire_year", "holder_name")
        end
      end
    end
  end
end