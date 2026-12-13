require "rails_helper"

RSpec.describe Api::V2::SubscStore::SaveConfiguration do
  describe ".call" do
    it "returns forbidden Result for non-admin payload test" do
      user = instance_double(User, admin_deel?: false, admin_client?: false)
      result = described_class.call(action: :test_connection_payload, current_user: user, params: {})

      expect(result).to be_a(Api::V2::Result)
      expect(result.status).to eq(:forbidden)
      expect(result.body).not_to have_key(:code)
    end
  end
end
