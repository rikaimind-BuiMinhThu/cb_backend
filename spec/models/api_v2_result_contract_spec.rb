require "rails_helper"

# Lightweight model-adjacent contract: ensure Result remains the V2 success detector
RSpec.describe "Api::V2 Result contract" do
  it "treats only ok/created/no_content as success" do
    expect(Api::V2::Result.ok).to be_success
    expect(Api::V2::Result.created(data: {})).to be_success
    expect(Api::V2::Result.no_content).to be_success
    expect(Api::V2::Result.forbidden).not_to be_success
    expect(Api::V2::Result.unprocessable(message: "x")).not_to be_success
  end
end
