# frozen_string_literal: true

module ApiV2
  module FeContract
    ROUTES_PATH = Rails.root.join("docs/api-v2-fe-contract-routes.json")

    module_function

    def routes_payload
      @routes_payload ||= JSON.parse(File.read(ROUTES_PATH))
    end

    def endpoints_for(domain)
      routes_payload.fetch("by_domain").fetch(domain.to_s)
    end

    def interpolate(path, world)
      path.to_s
          .gsub(":chatbot_id", world.chatbot.id.to_s)
          .gsub(":bot_id", world.chatbot.id.to_s)
          .gsub(":client_id", world.client.id.to_s)
          .gsub(":scenario_id", world.scenario.id.to_s)
          .gsub(":sc_id", world.scenario.id.to_s)
          .gsub(":user_id", "visitor-1")
          .gsub(":user_input_id", "visitor-1")
          .gsub(":email_id", world.email.id.to_s)
          .gsub(":id", world.chatbot.id.to_s)
          .gsub(":param", world.chatbot.id.to_s)
    end

    def public_path?(path)
      path.match?(%r{\A/api/v2/(sign_in|refresh_token|users/registrations|webhook|scenario_users|prefectures|cities|towns|get_address|jp_convert|shopify)}) ||
        path.include?("chat_body_version") ||
        path.include?("get_scenario_selected") ||
        path.include?("scenario_selected")
    end

    # Incomplete FE path stubs that are not mountable as-is.
    def skip_path?(path)
      path.match?(%r{/analytics/scenario_counts\z|/managements/chat_log\z|/chatbot_settings/withdrawal_preventions\z|/users/registrations\z})
    end
  end
end


RSpec.shared_examples "api v2 fe contract domain" do |domain|
  let(:world) { v2_world! }
  let(:headers) { v2_auth_headers(world.admin) }

  # Matrix coverage: GET probes (mutations need bodies — covered by strong assertions + existing gap specs).
  ApiV2::FeContract.endpoints_for(domain).each do |endpoint|
    method = endpoint.fetch("method").downcase
    path_template = endpoint.fetch("path")
    next unless method == "get"
    next if endpoint["be_route"].to_s.empty?
    next if ApiV2::FeContract.skip_path?(path_template)

    it "GET #{path_template} responds without legacy code key" do
      path = ApiV2::FeContract.interpolate(path_template, world)
      req_headers = ApiV2::FeContract.public_path?(path_template) ? {} : headers

      get path, headers: req_headers

      expect(response.status).to be_between(200, 499)
      if response.body.present? && response.media_type.to_s.include?("json")
        devise_gate = json_body["message"].to_s.include?("sign in before continuing")
        expect_no_code_key! unless devise_gate
      end
    end
  end
end
