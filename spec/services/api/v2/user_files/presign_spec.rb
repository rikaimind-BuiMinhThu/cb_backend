require "rails_helper"

RSpec.describe Api::V2::UserFiles::Presign do
  describe ".call" do
    it "returns an Api::V2::Result without a code key" do
      allow_any_instance_of(described_class).to receive(:call).and_return(
        Api::V2::Result.ok(message: "ok")
      )

      result = described_class.call(file_type: nil, user_id: nil, size: 1, timeplay: 1)

      expect(result).to be_a(Api::V2::Result)
      expect(result.status).to eq(:ok)
      expect(result.body).not_to have_key(:code)
    end
  end
end
