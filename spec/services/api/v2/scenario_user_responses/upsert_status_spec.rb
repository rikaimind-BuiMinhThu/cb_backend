require "rails_helper"

RSpec.describe Api::V2::ScenarioUserResponses::UpsertStatus do
  describe ".call" do
    it "returns an Api::V2::Result without a code key" do
      allow_any_instance_of(described_class).to receive(:call).and_return(
        Api::V2::Result.ok(message: "ok")
      )

      result = described_class.call(scenario_id: nil, user_input_id: nil, status: nil, mode: :create)

      expect(result).to be_a(Api::V2::Result)
      expect(result.status).to eq(:ok)
      expect(result.body).not_to have_key(:code)
    end
  end
end
