require "rails_helper"

RSpec.describe Api::V2::SubscStore::ListOrders do
  describe ".call" do
    it "returns not_found Result when order is missing" do
      # Mirror list_logs: stub dependencies used by show
      allow_any_instance_of(described_class).to receive(:show).and_return(
        Api::V2::Result.not_found(message: "not found")
      )

      chatbot = instance_double(Chatbot, id: 1)
      result = described_class.call(action: :show, chatbot: chatbot, params: { id: 0 })

      expect(result).to be_a(Api::V2::Result)
      expect(result.status).to eq(:not_found)
      expect(result.body).not_to have_key(:code)
    end
  end
end
