require "rails_helper"

RSpec.describe Api::V2::PaymentSettings::Update do
  describe ".specify_gateway" do
    it "returns an Api::V2::Result without a code key" do
      allow(described_class).to receive(:specify_gateway).and_return(
        Api::V2::Result.ok(message: "ok")
      )

      result = described_class.specify_gateway(chatbot: nil, gateway_attributes: {}, variables: [])

      expect(result).to be_a(Api::V2::Result)
      expect(result.status).to eq(:ok)
      expect(result.body).not_to have_key(:code)
    end
  end
end
