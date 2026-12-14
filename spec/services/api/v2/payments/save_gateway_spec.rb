require "rails_helper"

RSpec.describe Api::V2::Payments::SaveGateway do
  describe ".call" do
    it "returns forbidden Result for non-admin create" do
      user = instance_double(User, admin_deel?: false, admin_client?: false, id: 1)
      result = described_class.call(action: :create, current_user: user, params: {}, payment_params: {})

      expect(result).to be_a(Api::V2::Result)
      expect(result.status).to eq(:forbidden)
      expect(result.body).not_to have_key(:code)
    end
  end
end
