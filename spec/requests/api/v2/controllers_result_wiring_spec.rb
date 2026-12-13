require "rails_helper"

RSpec.describe "Api::V2 controllers Result wiring" do
  {
    "Api::V2::Analytics::ChatbotUsagesController" => true,
    "Api::V2::Analytics::ScenarioCountsController" => true,
    "Api::V2::Analytics::ScenarioPagesController" => true,
    "Api::V2::Analytics::UsersController" => true,
    "Api::V2::ChatbotSettings::WithdrawalPreventionsController" => true,
    "Api::V2::ChatbotsController" => false,
    "Api::V2::InstagramSettingsController" => true,
    "Api::V2::InstagramUsers::ConversionsController" => true,
    "Api::V2::InstagramUsers::CustomItemsController" => true,
    "Api::V2::InstagramUsers::LabelsController" => true,
    "Api::V2::InstagramUsers::SupportingUsersController" => true,
    "Api::V2::JpConvertController" => false,
    "Api::V2::Managements::ChatLogController" => true,
    "Api::V2::Managements::ChatbotsController" => true,
    "Api::V2::Managements::ClientEmailsController" => true,
    "Api::V2::Managements::ClientsController" => true,
    "Api::V2::Managements::ContactFormsController" => true,
    "Api::V2::Managements::EmailsController" => true,
    "Api::V2::Managements::FileController" => true,
    "Api::V2::Managements::HistoryClickUrlsController" => true,
    "Api::V2::Managements::InstagramUsersController" => true,
    "Api::V2::Managements::OrderConfirmMessageTemplatesController" => true,
    "Api::V2::Managements::PaymentHistoriesController" => true,
    "Api::V2::Managements::PlansController" => true,
    "Api::V2::Managements::PushMessageHistoriesController" => true,
    "Api::V2::Managements::PushMessagesController" => true,
    "Api::V2::Managements::ScenarioTemplatesController" => true,
    "Api::V2::Managements::ScenariosController" => true,
    "Api::V2::Managements::SeleniumResultsController" => true,
    "Api::V2::Managements::SmsTemplatesController" => true,
    "Api::V2::Managements::SubscStore::ApiConfigurationsController" => true,
    "Api::V2::Managements::SubscStore::ApiLogsController" => true,
    "Api::V2::Managements::SubscStore::OrdersController" => true,
    "Api::V2::Managements::SystemSettingsController" => true,
    "Api::V2::Managements::UserChatbotsController" => true,
    "Api::V2::Managements::UsersController" => true,
    "Api::V2::Managements::VariablesController" => true,
    "Api::V2::MessageManagements::HotTemplatesController" => true,
    "Api::V2::MessageManagements::IceBreakersController" => true,
    "Api::V2::MessageManagements::KeywordSettingsController" => true,
    "Api::V2::MessageManagements::MessageBagsController" => true,
    "Api::V2::MessageManagements::MessageGroupsController" => true,
    "Api::V2::MessageManagements::MessagesController" => true,
    "Api::V2::MessageManagements::PersistentMenusController" => true,
    "Api::V2::PaymentManagements::PaymentGatewaysController" => true,
    "Api::V2::PaymentManagements::PaymentManagementsController" => true,
    "Api::V2::PrefecturesController" => true,
    "Api::V2::ScenarioUsers::ConversionsController" => true,
    "Api::V2::ScenarioUsers::ScenarioUserResponsesController" => true,
    "Api::V2::ScenarioUsers::ScenarioUserResponsesMessageController" => true,
    "Api::V2::ScenarioUsers::ScenarioUserResponsesStatusController" => true,
    "Api::V2::ScenarioUsers::ScenarioUsersController" => true,
    "Api::V2::SessionsController" => true,
    "Api::V2::Shopify::CartsController" => true,
    "Api::V2::TokensController" => true,
    "Api::V2::Users::OmniauthCallbacksController" => true,
    "Api::V2::Users::RegistrationsController" => true,
  }.each do |controller_name, expected_renders_result|
    it "#{controller_name} loads and matches RendersResult expectation" do
      controller = controller_name.constantize
      if expected_renders_result
        expect(controller.ancestors.map(&:name)).to include("Api::V2::RendersResult")
      else
        # Controllers without RendersResult still must load for v2 routes
        expect(controller).to be < ApplicationController
      end
    end
  end
end
