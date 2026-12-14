require "rails_helper"

RSpec.describe "Api::V2 chat log statistic constant lookup", type: :request do
  let(:world) { v2_world! }
  let(:headers) { v2_auth_headers(world.admin) }

  it "returns bot statistics without the test-only nested constant" do
    if Api::V2::ScenarioUserResponses.const_defined?(:Statistic, false)
      Api::V2::ScenarioUserResponses.send(:remove_const, :Statistic)
    end

    get "/api/v2/managements/chat_log/statistic",
        params: { bot_id: world.chatbot.id },
        headers: headers

    expect(response).to have_http_status(:ok)
    body = JSON.parse(response.body)
    expect(body["message"].to_s).not_to include("uninitialized constant")
    expect(body).to have_key("statistic")
    expect(body).to have_key("overall")
  end
end
