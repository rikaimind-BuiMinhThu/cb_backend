require "rails_helper"

RSpec.describe Api::V2::Instagram::ConnectSettings do
  describe ".call" do
    it "returns ok Result for index with empty accounts" do
      user = instance_double(User, id: 1)
      relation = double("rel")
      allow(InstagramAccount).to receive(:where).and_return(relation)
      allow(relation).to receive(:includes).and_return([])

      result = described_class.call(action: :index, current_user: user, params: {})

      expect(result).to be_a(Api::V2::Result)
      expect(result.status).to eq(:ok)
      expect(result.body).not_to have_key(:code)
    end
  end
end
