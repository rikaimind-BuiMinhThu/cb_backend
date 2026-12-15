# Test-only stand-ins for constants referenced by Api::V2 but absent from this tree.
# Autoload real implementations first so production files are not shadowed.
%w[
  Api::V2::Lexica::ScenarioAssigner
  Api::V2::Lexica::UrlSafety
].each do |constant_name|
  constant_name.constantize
rescue NameError, Zeitwerk::NameError
  nil
end

unless defined?(Lexica)
  module Lexica
    class ScenarioOrder
      def self.start!(*); { json: { message: "queued" }, status: :ok }; end
      def self.status(*); { json: { message: "ok" }, status: :ok }; end
      def self.token_failure(*); { json: { message: "ok" }, status: :ok }; end
      def self.zeus_config(*); { json: { message: "ok" }, status: :ok }; end
      def self.sanitize_card_params!(*); true; end
    end

    class ScenarioAssigner
      def self.call(**); true; end
    end

    class BotOrders
      def self.list(**)
        { data: [], total: 0 }
      end

      def self.find_row(**); nil; end
      def self.detail_json(_row); {}; end
      def self.screenshot_available?(_row); false; end
      def self.step_screenshot_key(_row, _path); nil; end
    end
  end
end

unless defined?(Api::V2::Lexica::ScenarioAssigner)
  module Lexica
    class ScenarioAssigner
      def self.call(**); true; end
    end
  end
end

unless defined?(::SubscStore)
  module SubscStore
    class Error < StandardError
      attr_reader :body, :status

      def initialize(message = nil, body: {}, status: 422)
        super(message)
        @body = body
        @status = status
      end
    end

    class Credentials
      attr_reader :shop_url, :client_id, :client_secret

      def initialize(shop_url: nil, client_id: nil, client_secret: nil)
        @shop_url = shop_url
        @client_id = client_id
        @client_secret = client_secret
      end

      def complete?
        shop_url.present? && client_id.present? && client_secret.present?
      end
    end

    class Auth
      def initialize(_credentials); end
      def access_token; "token"; end
    end
  end
end

unless defined?(SubscStoreApiLog)
  class SubscStoreApiLog
    Fake = Struct.new(
      :id, :created_at, :api_action, :offer_kind, :success, :used_mock, :http_method,
      :path, :http_status, :error_message, :request_json, :response_json, :scenario_id, :user_input_id,
      keyword_init: true
    )

    def self.for_chatbot(_id)
      logs = [
        Fake.new(
          id: 1,
          created_at: Time.current,
          api_action: "create_order",
          offer_kind: "base",
          success: true,
          used_mock: false,
          http_method: "POST",
          path: "/orders",
          http_status: 200,
          error_message: nil,
          request_json: {},
          response_json: {},
          scenario_id: nil,
          user_input_id: nil
        )
      ]
      relation = Object.new
      relation.instance_variable_set(:@logs, logs)
      def relation.newest_first; self; end
      def relation.where(*); self; end
      def relation.count; @logs.size; end
      def relation.page(*); self; end
      def relation.per(*); @logs; end
      def relation.find_by(*); @logs.first; end
      def relation.order(*); @logs; end
      def relation.group_by
        Hash.new { |hash, _key| hash[_key] = @logs }
      end
      def relation.map(&block)
        @logs.map(&block)
      end
      relation
    end
  end
end

unless defined?(::Api::V2::SubscStore::PaymentConfig)
  class Api::V2::SubscStore::PaymentConfig
    def initialize(*); end
    def public_tokenize_config; { "ok" => true }; end
  end
end

unless defined?(Api::V2::Lexica::ClientChromeLimit)
  module Lexica
    class ClientChromeLimit
      def self.clamp_permitted!(permitted)
        permitted
      end

      def self.read_global
        3
      end

      def self.write_global(value)
        value
      end
    end
  end
end

unless defined?(Api::V2::Lexica::ScenarioAssigner)
  module Lexica
    class ScenarioAssigner
      def self.call(*)
        true
      end
    end
  end
end

unless defined?(::Api::V2::SubscStore::HttpClient)
  class Api::V2::SubscStore::HttpClient
    def initialize(_credentials); end
  end
end

unless defined?(::Api::V2::SubscStore::Catalog)
  class Api::V2::SubscStore::Catalog
    def initialize(_client); end
    def as_json(*)
      { products: [] }
    end
  end
end

unless defined?(::Api::V2::SubscStore::ConfirmDisplayMapper)
  class Api::V2::SubscStore::ConfirmDisplayMapper
    def initialize(**); end
    def success?; true; end
    def error_message; nil; end
    def as_json; {}; end
    def build; {}; end
  end
end

unless defined?(::Api::V2::SubscStore::Purchase)
  class Api::V2::SubscStore::Purchase
    def initialize(_credentials); end
    def payment_config; {}; end
    def confirm(_payload); { "ok" => true }; end
  end
end

unless defined?(::Api::V2::SubscStore::OrderPayloadBuilder)
  class Api::V2::SubscStore::OrderPayloadBuilder
    def initialize(*, **); end
    def build; {}; end
  end
end

unless defined?(::Api::V2::SubscStore::OrderChange)
  class Api::V2::SubscStore::OrderChange
    OFFER_KIND_UPSELL = "upsell"
    AFTER_ITEM_KEYS = %i[product_id quantity].freeze
    def initialize(_credentials); end
    def build_payload(*, **); {}; end
    def confirm_and_execute(*, **); { "ok" => true }; end
  end
end

unless defined?(::Api::V2::SubscStore::ApiCallLogger)
  class Api::V2::SubscStore::ApiCallLogger
    def self.record!(**); true; end
  end
end

if defined?(::Shopify::AuthService) && defined?(Api::V2::Shopify)
  unless Api::V2::Shopify.const_defined?(:AuthService)
    Api::V2::Shopify.const_set(:AuthService, ::Shopify::AuthService)
  end
end

unless defined?(Shopify::AuthService)
  module Shopify
    class AuthService
      def self.fetch_access_token(*, **); "token"; end
      def self.fetch_storefront_token(*, **); "token"; end
      def self.shopify_logger
        Logger.new(IO::NULL)
      end
    end
  end
  if defined?(Api::V2::Shopify) && !Api::V2::Shopify.const_defined?(:AuthService)
    Api::V2::Shopify.const_set(:AuthService, Shopify::AuthService)
  end
end

if defined?(Api::V2::ScenarioUserResponses) && defined?(::Api::V2::ScenarioUserResponses::Statistic)
  unless Api::V2::ScenarioUserResponses.const_defined?(:Statistic)
    Api::V2::ScenarioUserResponses.const_set(:Statistic, ::Api::V2::ScenarioUserResponses::Statistic)
  end
end

unless KeywordSetting.respond_to?(:active)
  KeywordSetting.scope :active, -> { all }
end

unless PaymentGateway.method_defined?(:zeus?)
  PaymentGateway.class_eval do
    def zeus?
      false
    end
  end
end

unless PaymentGateway.respond_to?(:charge_gateways)
  PaymentGateway.scope :charge_gateways, -> { all }
end

unless defined?(ScenarioUserResponseSeleniumResult) && ScenarioUserResponseSeleniumResult.respond_to?(:for_visitor)
  if defined?(ScenarioUserResponseSeleniumResult)
    ScenarioUserResponseSeleniumResult.define_singleton_method(:for_visitor) do |scenario_id, user_id|
      where(scenario_id: scenario_id, user_input_id: user_id)
    end
  end
end

%w[TamagoScenarioJob ShopifyJob EcForceJob RepeatPlusJob SubscStoreJob ContactFormMailJob].each do |job_name|
  unless Object.const_defined?(job_name)
    Object.const_set(job_name, Class.new do
      def self.perform_async(*); true; end
      def perform(*); true; end
    end)
  end
end

unless defined?(Api::V2::SubscStoreApiJob)
  class Api::V2::SubscStoreApiJob
    def perform(*); true; end
  end
end

unless defined?(FacebookManager::MessengerProfileService)
  module FacebookManager
    class MessengerProfileService
      def initialize(*); end
      def ice_breakers_status; { success: true, data: [] }; end
      def publish_ice_breakers(*); { success: true, data: {} }; end
      def remove_ice_breakers; { success: true, data: {} }; end
      def persistent_menu_status; { success: true, data: [] }; end
      def publish_persistent_menu(*); { success: true, data: {} }; end
      def remove_persistent_menu; { success: true, data: {} }; end
    end
  end
end

Rails.application.config.active_record.encryption.primary_key = "0" * 32
Rails.application.config.active_record.encryption.deterministic_key = "1" * 32
Rails.application.config.active_record.encryption.key_derivation_salt = "2" * 32
ActiveRecord::Encryption.configure(
  primary_key: "0" * 32,
  deterministic_key: "1" * 32,
  key_derivation_salt: "2" * 32
)

unless Client.method_defined?(:extra_config_hash)
  Client.class_eval do
    def extra_config_hash
      {}
    end
  end
end

unless Client.method_defined?(:lexica?)
  Client.class_eval do
    def lexica?
      enterprise_type.to_s == "lexica" || note.to_s == "lexica"
    end
  end
end

unless Scenario.method_defined?(:merged_extra_config_with)
  Scenario.class_eval do
    def merged_extra_config_with(_client)
      extra_config_hash
    end
  end
end

unless Scenario.method_defined?(:subsc_store_product_config_complete?)
  Scenario.class_eval do
    def subsc_store_product_config_complete?
      true
    end
  end
end

unless Scenario.method_defined?(:subsc_store_api_ready?)
  Scenario.class_eval do
    def subsc_store_api_ready?
      false
    end
  end
end

unless Scenario.method_defined?(:upsell_available?)
  Scenario.class_eval do
    def upsell_available?
      false
    end
  end
end

unless Scenario.method_defined?(:subsc_store_api_credentials)
  Scenario.class_eval do
    def subsc_store_api_credentials
      nil
    end
  end
end

unless Client.method_defined?(:subsc_store_api_configurations)
  Client.class_eval do
    def subsc_store_api_configurations
      relation = Object.new
      def relation.order(*)
        []
      end
      def relation.find_by(*)
        nil
      end
      def relation.find(*)
        nil
      end
      def relation.build(*)
        record = OpenStruct.new(id: 1, name: nil, shop_url: nil, persisted?: false, errors: OpenStruct.new(full_messages: []))
        def record.assign_attributes(*); self; end
        def record.save!; true; end
        def record.save; true; end
        def record.destroy!; true; end
        def record.deletion_blocked_reason; nil; end
        record
      end
      def relation.where(*)
        self
      end
      def relation.where_not(*)
        self
      end
      def relation.not(*)
        self
      end
      def relation.find_each(*)
        nil
      end
      def relation.map
        []
      end
      relation
    end
  end
end
