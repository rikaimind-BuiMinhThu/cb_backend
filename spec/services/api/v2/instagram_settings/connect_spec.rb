require "rails_helper"

RSpec.describe Api::V2::InstagramSettings::Connect do
  describe ".call" do
    it "returns an Api::V2::Result without a code key" do
      allow_any_instance_of(described_class).to receive(:call).and_return(
        Api::V2::Result.ok(message: "ok")
      )

      result = described_class.call(user_id: nil, ig_id: nil, page_id: nil, page_access_token: nil, fb_auth_response: {})

      expect(result).to be_a(Api::V2::Result)
      expect(result.status).to eq(:ok)
      expect(result.body).not_to have_key(:code)
    end
  end
end
