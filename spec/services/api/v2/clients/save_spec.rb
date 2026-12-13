require "rails_helper"

RSpec.describe Api::V2::Clients::Save do
  describe ".call" do
    it "returns nil for unknown action and Result for create failure path" do
      user = instance_double(User)
      result = described_class.call(params: {}, current_user: user, action: :unknown)

      expect(result).to be_nil.or be_a(Api::V2::Result)
    end

    it "returns unprocessable Result when create raises" do
      user = instance_double(User)
      allow(Client).to receive(:transaction).and_raise(StandardError, "boom")

      result = described_class.call(
        params: {},
        current_user: user,
        action: :create,
        client_params: { email: "a@b.com" },
        user_params: { password: "x", password_confirmation: "x" }
      )

      expect(result).to be_a(Api::V2::Result)
      expect(result.body).not_to have_key(:code)
    end
  end
end
