require "rails_helper"

RSpec.describe Api::V2::ChatbotAuthorization do
  let(:host) do
    Class.new do
      include Api::V2::ChatbotAuthorization

      attr_accessor :current_user, :params

      def initialize
        @params = {}
      end

      public :allowed_admin_roles?, :find_chatbot, :find_authorized_chatbot, :authorized_for_ig?
    end.new
  end

  describe "#allowed_admin_roles?" do
    it "is true for admin_deel" do
      host.current_user = instance_double(User, admin_deel?: true, admin_client?: false)
      expect(host.allowed_admin_roles?).to eq(true)
    end

    it "is true for admin_client" do
      host.current_user = instance_double(User, admin_deel?: false, admin_client?: true)
      expect(host.allowed_admin_roles?).to eq(true)
    end

    it "is false for staff" do
      host.current_user = instance_double(User, admin_deel?: false, admin_client?: false)
      expect(host.allowed_admin_roles?).to eq(false)
    end
  end

  describe "#find_chatbot" do
    it "looks up by bot_id" do
      chatbot = instance_double(Chatbot)
      host.params = { bot_id: 9 }
      allow(Chatbot).to receive(:find_by).with(id: 9).and_return(chatbot)
      expect(host.find_chatbot).to eq(chatbot)
    end
  end

  describe "#find_authorized_chatbot" do
    it "returns nil when chatbot is missing" do
      host.params = { bot_id: 1 }
      allow(Chatbot).to receive(:find_by).and_return(nil)
      expect(host.find_authorized_chatbot).to be_nil
    end

    it "returns chatbot for admin_deel" do
      chatbot = instance_double(Chatbot)
      host.params = { bot_id: 1 }
      host.current_user = instance_double(User, admin_deel?: true, admin_client?: false)
      allow(Chatbot).to receive(:find_by).and_return(chatbot)
      expect(host.find_authorized_chatbot).to eq(chatbot)
    end
  end

  describe "#authorized_for_ig?" do
    it "is true for admin_deel" do
      host.current_user = instance_double(User, admin_deel?: true, admin_client?: false)
      expect(host.authorized_for_ig?(instance_double(Chatbot))).to eq(true)
    end

    it "is false for staff" do
      host.current_user = instance_double(User, admin_deel?: false, admin_client?: false)
      expect(host.authorized_for_ig?(instance_double(Chatbot))).to eq(false)
    end
  end
end
