require "rails_helper"

RSpec.describe Api::V2::SeleniumResults::Screenshot do
  describe ".call" do
    it "returns not_found Result when row is missing" do
      bot_orders = Class.new do
        def self.find_row(**); nil; end
        def self.screenshot_available?(_); false; end
      end
      stub_const("Api::V2::Lexica::BotOrders", bot_orders)

      result = described_class.call(chatbot_id: 1, client_id: 1, id: 1)

      expect(result).to be_a(Api::V2::Result)
      expect(result.status).to eq(:not_found)
      expect(result.body).not_to have_key(:code)
    end
  end
end
