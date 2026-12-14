module ScenarioExtraConfig
  extend ActiveSupport::Concern

  def extra_config_hash
    return {} if extra_config.blank?

    JSON.parse(extra_config)
  rescue JSON::ParserError
    {}
  end

  def extra_config_hash=(value)
    self.extra_config = value.present? ? JSON.generate(value.as_json) : nil
  end

  def merged_extra_config_with(client)
    client_extra = client.respond_to?(:extra_config_hash) ? client.extra_config_hash : {}
    client_extra.to_h.merge(extra_config_hash)
  end
end
