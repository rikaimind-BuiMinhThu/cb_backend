require "rails_helper"

RSpec.describe Api::V2::SubscStore::ListLogs do
  describe ".call" do
    it "returns not_found Result when log row is missing" do
      relation = double("rel", find_by: nil)
      log_model = Class.new do
        def self.for_chatbot(_id); end
      end
      allow(log_model).to receive(:for_chatbot).and_return(relation)
      stub_const("SubscStoreApiLog", log_model)

      chatbot = instance_double(Chatbot, id: 1)
      result = described_class.call(action: :show, chatbot: chatbot, params: { id: 0 })

      expect(result).to be_a(Api::V2::Result)
      expect(result.status).to eq(:not_found)
      expect(result.body).not_to have_key(:code)
    end
  end
end
