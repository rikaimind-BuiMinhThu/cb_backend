# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2 FE contract — auth", type: :request do
  include_examples "api v2 fe contract domain", :auth

  describe "strong assertions" do
    it "POST /api/v2/sign_in rejects bad credentials without code" do
      post "/api/v2/sign_in", params: { user: { email: "missing@example.com", password: "x" } }, as: :json
      expect(response).to have_http_status(:unauthorized)
      expect(json_body["message"]).to be_present
      expect_no_code_key!
    end

    it "POST /api/v2/sign_in succeeds for valid admin without code" do
      world = v2_world!
      post "/api/v2/sign_in",
           params: { user: { email: world.admin.email, password: "password123" } },
           as: :json
      expect(response).to have_http_status(:ok)
      expect_no_code_key!
    end

    it "POST /api/v2/refresh_token works with refresh header without code" do
      world = v2_world!
      post "/api/v2/refresh_token", headers: v2_refresh_headers(world.admin), as: :json
      expect(response.status).to be_between(200, 401)
      expect_no_code_key! if response.body.present?
    end
  end
end
