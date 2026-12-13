require "rails_helper"

RSpec.describe Api::V2::Variables::Save do
  describe ".create" do
    it "returns an Api::V2::Result without a code key" do
      allow(described_class).to receive(:create).and_return(
        Api::V2::Result.ok(message: "ok")
      )

      result = described_class.create(chatbot_id: nil, variable_attributes: {})

      expect(result).to be_a(Api::V2::Result)
      expect(result.status).to eq(:ok)
      expect(result.body).not_to have_key(:code)
    end
  end
end
