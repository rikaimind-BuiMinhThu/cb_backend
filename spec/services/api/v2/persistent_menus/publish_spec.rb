require "rails_helper"

RSpec.describe Api::V2::PersistentMenus::Publish do
  describe ".status" do
    it "returns an Api::V2::Result without a code key" do
      allow(described_class).to receive(:status).and_return(
        Api::V2::Result.ok(message: "ok")
      )

      result = described_class.status(instagram_account: nil, ig_id: nil)

      expect(result).to be_a(Api::V2::Result)
      expect(result.status).to eq(:ok)
      expect(result.body).not_to have_key(:code)
    end
  end
end
