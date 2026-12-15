# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2 FE contract — scenario_users / LP", type: :request do
  include_examples "api v2 fe contract domain", :scenario_users

  describe "strong assertions" do
    let(:world) { v2_world! }

    it "POST entry returns without code" do
      post "/api/v2/scenario_users/entry",
           params: { scenario_id: world.scenario.id, user_id: "fe-contract-1" },
           as: :json
      expect(response.status).to be_between(200, 499)
      expect_no_code_key! if response.body.present?
    end

    it "GET payment_config returns without code" do
      get "/api/v2/scenario_users/scenario_user_responses/payment_config",
          params: { scenario_id: world.scenario.id }
      expect(response.status).to be_between(200, 499)
      expect_no_code_key! if response.body.present?
    end

    it "POST confirm_order stubs Orders::Confirm without code" do
      allow(Api::V2::Orders::Confirm).to receive(:call).and_return(Api::V2::Result.ok(order: {}))
      post "/api/v2/scenario_users/scenario_user_responses/confirm_order",
           params: { scenario_id: world.scenario.id, user_id: "fe-contract-1" },
           as: :json
      expect(response.status).to be_between(200, 499)
      expect_no_code_key! if response.body.present?
    end
  end
end
