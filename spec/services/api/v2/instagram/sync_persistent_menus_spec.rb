require "rails_helper"

RSpec.describe Api::V2::Instagram::SyncPersistentMenus do
  describe ".call" do
    it "returns not_found Result when persistent menu is missing" do
      account = instance_double(InstagramAccount, id: 1)
      user = instance_double(User, instagram_account: account)
      allow(PersistentMenu).to receive(:find_by).and_return(nil)

      result = described_class.call(action: :show, current_user: user, params: { id: 0 })

      expect(result).to be_a(Api::V2::Result)
      expect(result.status).to eq(:not_found)
      expect(result.body).not_to have_key(:code)
    end
  end
end
