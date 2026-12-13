require "rails_helper"

RSpec.describe Api::V2::Messages::Save do
  describe ".call" do
    it "returns not_found Result for missing message on update" do
      allow(Message).to receive(:find_by).and_return(nil)
      result = described_class.call(action: :update, params: { id: 0 }, message_params: {})

      expect(result).to be_a(Api::V2::Result)
      expect(result.status).to eq(:not_found)
      expect(result.body).not_to have_key(:code)
    end
  end
end
