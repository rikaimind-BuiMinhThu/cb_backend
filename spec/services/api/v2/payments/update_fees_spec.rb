require "rails_helper"

RSpec.describe Api::V2::Payments::UpdateFees do
  describe ".call" do
    it "returns forbidden or not_found Result for non-admin fee update" do
      user = instance_double(User, admin_deel?: false, admin_client?: false, id: 1)
      allow(Chatbot).to receive(:find_by).and_return(nil)

      result = described_class.call(
        action: :update_settlement_fee,
        current_user: user,
        params: { id: 1 },
        attributes: {}
      )

      expect(result).to be_a(Api::V2::Result)
      expect([:forbidden, :not_found]).to include(result.status)
      expect(result.body).not_to have_key(:code)
    end
  end
end
