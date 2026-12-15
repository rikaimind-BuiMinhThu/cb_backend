require "faraday"
require "json"
require "uri"

module Api
  module V2
    module SubscStore
  class HttpClient
    # Hosts that may keep http:// (local mock / Docker Desktop host gateway).
    LOCAL_HTTP_HOSTS = %w[127.0.0.1 localhost host.docker.internal].freeze

    def self.normalize_host(shop_url)
      host = shop_url.to_s.strip
      host = host.sub(%r{\Ahttps?://}i, "")
      host = host.sub(%r{/+\z}, "")
      host = host.sub(%r{/admin\z}i, "")
      host
    end

    def self.api_base_url(shop_url)
      raw = shop_url.to_s.strip
      raise Error, "shop_url is blank" if raw.blank?

      if raw.match?(%r{\Ahttps?://}i)
        uri = URI.parse(raw)
        host = uri.host.to_s
        raise Error, "shop_url is blank" if host.blank?

        scheme = loopback_http?(uri) ? "http" : "https"
        port_suffix = uri.port && !default_port?(uri) ? ":#{uri.port}" : ""
        return "#{scheme}://#{host}#{port_suffix}/api/v1"
      end

      host = normalize_host(raw)
      raise Error, "shop_url is blank" if host.blank?

      hostname = host.split(":", 2).first
      if local_http_host?(hostname)
        return "http://#{host}/api/v1"
      end

      "https://#{host}/api/v1"
    end

    def self.local_http_host?(hostname)
      LOCAL_HTTP_HOSTS.include?(hostname.to_s.downcase)
    end

    def self.loopback_http?(uri)
      return false unless uri.is_a?(URI::HTTP)
      return false if uri.scheme.to_s.downcase != "http"

      local_http_host?(uri.host)
    end
    private_class_method :loopback_http?

    def self.default_port?(uri)
      return true if uri.port.nil?
      return true if uri.scheme.to_s.downcase == "http" && uri.port == 80
      return true if uri.scheme.to_s.downcase == "https" && uri.port == 443

      false
    end
    private_class_method :default_port?

    def initialize(credentials_source)
      @credentials = Credentials.from(credentials_source)
      @base_url = self.class.api_base_url(@credentials.shop_url)
    end

    def post(path, body = {})
      request(:post, path, body)
    end

    def put(path, body = {})
      request(:put, path, body)
    end

    def patch(path, body = {})
      request(:patch, path, body)
    end

    def get(path, params = {})
      request(:get, path, nil, params)
    end

    private

    def request(method, path, body = nil, params = {})
      # Faraday treats "/foo" as site-root absolute and drops base path "/api/v1".
      normalized_path = path.to_s.sub(%r{\A/+}, "")
      response = connection.public_send(method) do |req|
        req.url normalized_path
        req.params.update(params) if params.present?
        req.body = JSON.generate(body) unless body.nil? || method == :get
      end

      parsed = parse_body(response.body)
      if html_response?(response, parsed)
        raise Error.new(
          "SubscStore API #{method.upcase} /#{normalized_path} returned HTML instead of JSON",
          status: response.status,
          body: parsed
        )
      end
      unless response.success?
        raise Error.new(
          "SubscStore API #{method.upcase} /#{normalized_path} failed (#{response.status})",
          status: response.status,
          body: parsed
        )
      end
      parsed
    end

    def html_response?(response, parsed)
      content_type = response.headers["content-type"].to_s
      return true if content_type.include?("text/html")
      return true if parsed.is_a?(Hash) && parsed["raw"].to_s.match?(%r{\A\s*<(!DOCTYPE|html|div)}i)

      false
    end

    def connection
      @connection ||= Faraday.new(url: @base_url) do |f|
        f.headers["Content-Type"] = "application/json"
        f.headers["Authorization"] = "Bearer #{access_token}"
        f.options.timeout = 60
        f.options.open_timeout = 15
        f.adapter Faraday.default_adapter
      end
    end

    def access_token
      @access_token ||= Auth.new(@credentials).access_token
    end

    def parse_body(body)
      return {} if body.blank?

      JSON.parse(body)
    rescue JSON::ParserError
      { "raw" => body }
    end
  end
end
  end
end
