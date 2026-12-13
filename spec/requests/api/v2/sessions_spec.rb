require "rails_helper"

RSpec.describe "Api::V2::Sessions", type: :request do
  it "returns unauthorized without a code key for bad credentials" do
    post "/api/v2/sign_in", params: { user: { email: "missing@example.com", password: "x" } }

    expect(response).to have_http_status(:unauthorized)
    expect(json_body["message"]).to be_present
    expect_no_code_key!
  end
end
