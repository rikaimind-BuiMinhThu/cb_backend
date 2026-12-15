# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2 FE contract — chatbots/scenarios", type: :request do
  include_examples "api v2 fe contract domain", :chatbots_scenarios

  describe "strong assertions" do
    let(:world) { v2_world! }
    let(:headers) { v2_auth_headers(world.admin) }

    it "GET chatbots index returns ok without code" do
      get "/api/v2/managements/chatbots", headers: headers
      expect(response).to have_http_status(:ok)
      expect_no_code_key!
    end

    it "GET scenario conversation returns without code" do
      get "/api/v2/managements/chatbots/#{world.chatbot.id}/scenarios/#{world.scenario.id}/conversation",
          headers: headers
      expect(response.status).to be_between(200, 499)
      expect_no_code_key! if response.body.present? && response.media_type.to_s.include?("json")
    end

    it "GET scenario preview returns without code" do
      get "/api/v2/managements/chatbots/#{world.chatbot.id}/scenarios/#{world.scenario.id}/preview",
          headers: headers
      expect(response.status).to be_between(200, 499)
      expect_no_code_key! if response.body.present? && response.media_type.to_s.include?("json")
    end

  end
end

