module Api
  module V2
    module SubscStore
  class Credentials
    attr_reader :shop_url, :client_id, :client_secret

    def self.from(source)
      return source if source.is_a?(self)
      raise ArgumentError, "credentials source is blank" if source.blank?

      if source.respond_to?(:api_client_id)
        new(
          shop_url: source.shop_url,
          client_id: source.api_client_id,
          client_secret: source.api_client_secret
        )
      else
        new(
          shop_url: source.shop_url,
          client_id: source.client_id,
          client_secret: source.client_secret
        )
      end
    end

    def initialize(shop_url:, client_id:, client_secret:)
      @shop_url = shop_url
      @client_id = client_id
      @client_secret = client_secret
    end

    def complete?
      shop_url.present? && client_id.present? && client_secret.present?
    end
  end
end
  end
end
