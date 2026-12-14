require "rails_helper"

RSpec.describe Api::V2::Chatbots::Sdk do
  describe ".call" do
    it "returns bad_request Result for unknown action" do
      result = described_class.call(action: :unknown, chatbot_id: 1)

      expect(result).to be_a(Api::V2::Result)
      expect(result.status).to eq(:bad_request)
      expect(result.body).not_to have_key(:code)
    end
  end
end
