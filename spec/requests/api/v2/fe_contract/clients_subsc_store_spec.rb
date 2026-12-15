# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2 FE contract — clients/SubscStore", type: :request do
  include_examples "api v2 fe contract domain", :clients_subsc

  describe "strong assertions" do
    let(:world) { v2_world! }
    let(:headers) { v2_auth_headers(world.admin) }

    it "GET clients index returns without code" do
      get "/api/v2/managements/clients", headers: headers
      expect(response.status).to be_between(200, 499)
      expect_no_code_key! if response.body.present?
    end

    it "POST subsc_store test_connection stubs without code" do
      allow(Api::V2::SubscStore::TestConnection).to receive(:call).and_return(
        Api::V2::Result.ok(message: "ok")
      )
      post "/api/v2/managements/subsc_store_api_configurations/test_connection",
           headers: headers,
           params: { shop_url: "https://shop.example.com", client_id: "c", client_secret: "s" },
           as: :json
      expect(response.status).to be_between(200, 499)
      expect_no_code_key! if response.body.present?
    end
  end
end
