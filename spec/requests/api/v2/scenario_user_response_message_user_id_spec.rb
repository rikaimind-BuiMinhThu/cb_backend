require "rails_helper"

RSpec.describe "Api::V2 scenario user response message history", type: :request do
  let(:world) { v2_world! }

  it "rejects a blank user_id instead of raising a database null error" do
    post "/api/v2/scenario_users/scenario_user_responses_message",
         params: {
           scenario_id: world.scenario.id,
           user_id: nil,
           msgs: [{ id: 1, type: "appear" }]
         },
         as: :json

    expect(response).not_to have_http_status(:internal_server_error)
    expect(response).to have_http_status(:bad_request)
    expect(ScenarioUserResponseMessage.where(scenario_id: world.scenario.id).count).to eq(0)
  end
end
