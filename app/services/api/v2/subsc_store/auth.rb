require "faraday"
require "json"

module Api
  module V2
    module SubscStore
  class Auth
    def initialize(credentials_source)
      @credentials = Credentials.from(credentials_source)
    end

    def access_token
      raise Error, "client_id is blank" if @credentials.client_id.blank?
      raise Error, "client_secret is blank" if @credentials.client_secret.blank?

      response = Faraday.post(token_url) do |req|
        req.headers["Content-Type"] = "application/json"
        req.options.timeout = 30
        req.body = JSON.generate(
          client_id: @credentials.client_id,
          client_secret: @credentials.client_secret
        )
      end

      parsed = parse_body(response.body)
      token = parsed["access_token"] || parsed.dig("data", "access_token")
      unless response.success? && token.present?
        raise Error.new("Failed to issue SubscStore access token", status: response.status, body: parsed)
      end
      token
    end

    private

    def parse_body(body)
      return {} if body.blank?

      JSON.parse(body)
    rescue JSON::ParserError
      { "raw" => body }
    end

    def token_url
      "#{HttpClient.api_base_url(@credentials.shop_url)}/external_cooperation/access_tokens"
    end
  end
end
  end
end
