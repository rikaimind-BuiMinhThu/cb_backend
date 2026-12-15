require "rails_helper"

RSpec.describe Api::V2::ChatLogs::Index do
  describe ".call" do
    it "does not save Scenario records when listing" do
      relation = instance_double(ActiveRecord::Relation)
      allow(Scenario).to receive(:where).with(chatbot_id: 10).and_return(relation)
      allow(relation).to receive(:select).with(:id).and_return(relation)
      allow(relation).to receive(:to_a).and_return([])

      response_relation = instance_double(ActiveRecord::Relation)
      allow(ScenarioUserResponse).to receive(:select).and_return(response_relation)
      allow(response_relation).to receive(:where).and_return(response_relation)
      allow(response_relation).to receive(:group).and_return(response_relation)
      allow(response_relation).to receive(:order).and_return(response_relation)

      chat_log = instance_double(Api::V2::ChatLog, get_grouped_response: [])
      allow(Api::V2::ChatLog).to receive(:new).and_return(chat_log)

      expect(Scenario).not_to receive(:new)
      expect_any_instance_of(Scenario).not_to receive(:save) if defined?(Scenario)

      result = described_class.call(bot_id: 10)

      expect(result).to be_success
      expect(result.status).to eq(:ok)
      expect(result.body).to include(:scenarios, :chats)
      expect(result.body).not_to have_key(:code)
    end
  end
end
