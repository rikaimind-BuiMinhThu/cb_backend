module Api
  module V2
    module Clients
      class Save
        def self.call(params:, current_user:, action:, **opts)
          svc = new(params: params, current_user: current_user)
          case action.to_sym
          when :create then svc.create(client_params: opts[:client_params], user_params: opts[:user_params])
          when :update then svc.update(client: opts[:client], client_params: opts[:client_params])
          end
        end

        def initialize(params:, current_user:)
          @params = params
          @current_user = current_user
        end

        def create(client_params:, user_params:)
          client = nil
          Client.transaction do
            User.transaction do
              create_attrs = client_create_params(client_params).to_h.with_indifferent_access
              nested_configs = create_attrs.delete(:subsc_store_api_configurations_attributes)
              client = Client.new(create_attrs.except(:subsc_store_api_configurations_attributes))
              build_subsc_store_api_configurations(client, nested_configs)
              if client.save!
                user = User.new(
                  email: client_params[:email],
                  password: user_params[:password],
                  password_confirmation: user_params[:password_confirmation],
                  role: "admin_client",
                  client_id: client.id
                )
                user.save!
              end
            end
          end
          ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success"), data: { id: client.id })
        rescue ActiveRecord::RecordInvalid => e
          Rails.logger.error("[::Api::V2::Clients::Save#create] #{e.class}: #{e.message}")
          ::Api::V2::Result.unprocessable(
            message: e.record.errors.full_messages.join(", "),
            errors: e.record.errors.full_messages
          )
        rescue StandardError => e
          Rails.logger.error("[::Api::V2::Clients::Save#create] #{e.class}: #{e.message}")
          ::Api::V2::Result.unprocessable(message: e.to_s)
        end

        def update(client:, client_params:)
          Client.transaction do
            sync_subsc_store_api_configurations!(client) if sync_subsc_store_api_configurations?
            unless client.update(client_update_params(client_params))
              raise ActiveRecord::RecordInvalid, client
            end
          end
          ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success"))
        rescue ActiveRecord::RecordInvalid => e
          Rails.logger.error("[::Api::V2::Clients::Save#update] #{e.class}: #{e.message}")
          messages = e.record.errors.full_messages.presence || [I18n.t("api.v2.messages.fail")]
          ::Api::V2::Result.unprocessable(message: messages.join(", "), errors: messages)
        end

        private

        def client_create_params(client_params)
          clamp_lexica_max_chrome(strip_blank_reply_smtp_password(client_params))
        end

        def client_update_params(client_params)
          permitted = strip_blank_reply_smtp_password(client_params)
          unless @current_user.admin_deel?
            permitted = permitted.except(:lexica_max_chrome)
          end
          clamp_lexica_max_chrome(permitted.except(:subsc_store_api_configurations_attributes))
        end

        def sync_subsc_store_api_configurations?
          @params[:client].present? && (
            @params[:client].key?(:subsc_store_api_configurations_attributes) ||
            @params[:client].key?(:subsc_store_api_configurations) ||
            @params[:client].key?("subsc_store_api_configurations_attributes") ||
            @params[:client].key?("subsc_store_api_configurations")
          )
        end

        def normalize_subsc_store_config_rows(rows)
          rows = rows.to_unsafe_h if rows.respond_to?(:to_unsafe_h)
          rows = rows.values if rows.is_a?(Hash)
          Array(rows)
        end

        def build_subsc_store_api_configurations(client, rows)
          normalize_subsc_store_config_rows(rows).each do |row|
            attrs = row.respond_to?(:to_unsafe_h) ? row.to_unsafe_h : row
            attrs = attrs.with_indifferent_access
            next if ActiveModel::Type::Boolean.new.cast(attrs[:_destroy])

            client.subsc_store_api_configurations.build(
              assignable_subsc_store_api_attributes(attrs, record: nil)
            )
          end
        end

        def sync_subsc_store_api_configurations!(client)
          rows = @params[:client][:subsc_store_api_configurations_attributes]
          rows = @params[:client][:subsc_store_api_configurations] if rows.blank?
          rows = normalize_subsc_store_config_rows(rows)

          keep_ids = []
          rows.each do |row|
            attrs = row.respond_to?(:to_unsafe_h) ? row.to_unsafe_h : row
            attrs = attrs.with_indifferent_access
            next if ActiveModel::Type::Boolean.new.cast(attrs[:_destroy])

            record = if attrs[:id].present?
              client.subsc_store_api_configurations.find(attrs[:id])
            else
              client.subsc_store_api_configurations.build
            end
            record.assign_attributes(assignable_subsc_store_api_attributes(attrs, record: record))
            record.save!
            keep_ids << record.id
          end

          client.subsc_store_api_configurations.where.not(id: keep_ids).find_each do |config|
            reason = config.deletion_blocked_reason
            if reason.present?
              client.errors.add(:base, reason)
              raise ActiveRecord::RecordInvalid, client
            end

            config.destroy!
          end
        end

        def assignable_subsc_store_api_attributes(attrs, record:)
          assigned = {
            name: attrs[:name],
            shop_url: attrs[:shop_url],
            api_client_id: attrs[:api_client_id]
          }
          secret = attrs[:api_client_secret]
          keep_existing_secret = record&.persisted? && SubscStoreApiConfiguration.blank_or_masked_secret?(secret)
          assigned[:api_client_secret] = secret unless keep_existing_secret
          assigned
        end

        def clamp_lexica_max_chrome(permitted)
          ::Api::V2::Lexica::ClientChromeLimit.clamp_permitted!(permitted)
        end

        def strip_blank_reply_smtp_password(permitted)
          if permitted[:reply_smtp_gmail_app_password].blank?
            permitted = permitted.except(:reply_smtp_gmail_app_password)
          end
          permitted
        end
      end
    end
  end
end