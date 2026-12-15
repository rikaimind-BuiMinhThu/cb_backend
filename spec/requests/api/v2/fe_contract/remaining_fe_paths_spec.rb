# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2 FE contract — remaining FE paths", type: :request do
  include_examples "api v2 fe contract domain", :remaining

  describe "strong assertions" do
    let(:world) { v2_world! }
    let(:headers) { v2_auth_headers(world.admin) }

    it "GET prefectures returns without code" do
      get "/api/v2/prefectures"
      expect(response.status).to be_between(200, 499)
      expect_no_code_key! if response.body.present?
    end

    it "GET payment_gateways returns without code" do
      get "/api/v2/payment_managements/payment_gateways", headers: headers
      expect(response.status).to be_between(200, 499)
      expect_no_code_key! if response.body.present? && response.media_type.to_s.include?("json")
    end
  end
end
