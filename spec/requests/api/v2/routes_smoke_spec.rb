require "rails_helper"

RSpec.describe "Api::V2 routes smoke", type: :request do
  [
    ["/api/v2/sign_in", :post],
    ["/api/v2/refresh_token", :post],
    ["/api/v2/managements/chatbots", :get],
    ["/api/v2/managements/clients", :get],
    ["/api/v2/managements/chat_log/1/list", :get],
    ["/api/v2/managements/push_messages", :get],
    ["/api/v2/managements/push_messages", :post],
    ["/api/v2/managements/push_messages/1", :get],
    ["/api/v2/managements/push_messages/1", :patch],
    ["/api/v2/managements/push_messages/1", :put],
    ["/api/v2/managements/push_messages/1", :delete],
    ["/api/v1/managements/push_messages", :get],
    ["/api/v1/managements/push_messages", :post],
    ["/api/v1/managements/push_messages/1", :get],
    ["/api/v1/managements/push_messages/1", :patch],
    ["/api/v1/managements/push_messages/1", :put],
    ["/api/v1/managements/push_messages/1", :delete],
    ["/api/v2/analytics/users", :get],
    ["/api/v2/scenario_users/entry", :post],
    ["/api/v2/shopify/product_variants", :get],
    ["/api/v2/prefectures", :get],
    ["/api/v2/webhook", :get],
  ].each do |path, verb|
    it "#{verb.upcase} #{path} is recognized" do
      expect {
        Rails.application.routes.recognize_path(path, method: verb)
      }.not_to raise_error
    end
  end
end
