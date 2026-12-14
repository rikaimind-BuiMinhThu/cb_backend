RSpec.shared_examples "returns ok without code" do
  it "responds with 200 and no code key" do
    expect(response).to have_http_status(:ok)
    expect(json_body).not_to have_key("code")
  end
end

RSpec.shared_examples "returns forbidden" do
  it "responds with 403 and a message" do
    expect(response).to have_http_status(:forbidden)
    expect(json_body["message"]).to be_present
    expect(json_body).not_to have_key("code")
  end
end

RSpec.shared_examples "returns unprocessable" do
  it "responds with 422 and a message" do
    expect(response).to have_http_status(:unprocessable_entity)
    expect(json_body["message"]).to be_present
    expect(json_body).not_to have_key("code")
  end
end
