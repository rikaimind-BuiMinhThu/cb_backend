# Api::V2 FE → BE contract matrix

Generated from `EC-ChatBot-Frontend/Instagram_Chatbot/src/v2` joined to `rails routes -g api/v2`.

**Coverage rule:** FE-called endpoints only. `every_route_spec.rb` is smoke-only.

- FE endpoints listed: **77**
- Matched to BE route: **70**
- Marked covered (focused request specs): **53**
- Missing focused contract: **23**
- V1 leftovers: **1**

| METHOD | Path | FE source | BE controller#action | Spec status |
|--------|------|----------|----------------------|-------------|
| ? | `/api/v2/analytics/chatbot_usages/message` | `src/v2/views/Dashboard/constants.js` | `` | missing |
| ? | `/api/v2/analytics/chatbot_usages/user` | `src/v2/views/Dashboard/constants.js` | `` | missing |
| ? | `/api/v2/analytics/scenario_counts` | `src/v2/views/Report/constants.js` | `` | covered |
| ? | `/api/v2/analytics/scenario_counts/:param` | `src/v2/views/LpChat/chatWindow/Constants.jsx` | `api/v2/analytics/scenario_counts#show` | covered |
| ? | `/api/v2/analytics/users` | `src/v2/views/Dashboard/constants.js` | `api/v2/analytics/users#index` | covered |
| ? | `/api/v2/chatbot_settings/withdrawal_preventions` | `src/v2/views/AdvanceSetting/withdrawalPreventionConstants.js` | `` | covered |
| ? | `/api/v2/chatbot_settings/withdrawal_preventions/:param` | `src/v2/views/LpChat/chatWindow/Constants.jsx` | `api/v2/chatbot_settings/withdrawal_preventions#show` | covered |
| ? | `/api/v2/cities` | `src/v2/views/LpChat/chatWindow/Constants.jsx` | `api/v2/prefectures#get_cities` | missing |
| ? | `/api/v2/get_address_from_zip_code` | `src/v2/views/ClientManagement/utils/fetchAddressFromZipCode.js` | `api/v2/prefectures#get_address_from_zip_code` | covered |
| ? | `/api/v2/instagram_connect` | `src/v2/api/constants.js` | `api/v2/instagram_settings#connect` | covered |
| ? | `/api/v2/jp_convert` | `src/v2/views/LpChat/chatWindow/Constants.jsx` | `api/v2/jp_convert#convert` | covered |
| ? | `/api/v2/logout_fb` | `src/v2/api/constants.js` | `api/v2/instagram_settings#logout_fb` | covered |
| ? | `/api/v2/managements/chat_log` | `src/v2/views/Report/constants.js` | `` | covered |
| ? | `/api/v2/managements/chat_log/statistic` | `src/v2/views/Report/constants.js` | `api/v2/managements/chat_log#statistic` | covered |
| ? | `/api/v2/managements/chatbots` | `src/v2/views/BotManagement/botDemoConstants.js` | `api/v2/managements/chatbots#index` | covered |
| ? | `/api/v2/managements/chatbots/:param` | `src/v2/views/LpChat/chatWindow/Constants.jsx` | `api/v2/managements/chatbots#show` | covered |
| GET | `/api/v2/managements/chatbots/:param` | `src/v2/views/BotOrdersGate.jsx` | `api/v2/managements/chatbots#show` | covered |
| ? | `/api/v2/managements/chatbots/:param/scenarios/:param/conversation` | `src/v2/views/ScenarioSetting/hooks/useScenario.js` | `api/v2/managements/scenarios#detail_conversation` | missing |
| ? | `/api/v2/managements/chatbots/:param/scenarios/:param/preview` | `src/v2/views/LpChat/chatWindow/Constants.jsx` | `api/v2/managements/scenarios#preview` | missing |
| GET | `/api/v2/managements/chatbots/:param/scenarios/:param/preview` | `src/v2/views/Report/ChatLog/BotChatLog.jsx` | `api/v2/managements/scenarios#preview` | missing |
| ? | `/api/v2/managements/chatbots/:param/scenarios/:param/subsc_store_catalog` | `src/v2/views/ScenarioSetting/hooks/useScenario.js` | `api/v2/managements/scenarios#subsc_store_catalog` | missing |
| ? | `/api/v2/managements/chatbots/:param/variables` | `src/v2/views/VariableManagement/variableUtils.js` | `api/v2/managements/variables#index` | missing |
| GET | `/api/v2/managements/chatbots/:param/variables` | `src/v2/views/PushMessage/SavePushMessageDialog.jsx` | `api/v2/managements/variables#index` | missing |
| POST | `/api/v2/managements/chatbots/:param/variables` | `src/v2/views/ScenarioSetting/hooks/useScenarioMessageActions.js` | `api/v2/managements/variables#create` | missing |
| ? | `/api/v2/managements/chatbots/:param/variables/:param` | `src/v2/views/VariableManagement/variableUtils.js` | `api/v2/managements/variables#show` | missing |
| ? | `/api/v2/managements/client_emails` | `src/v2/views/AccountSettings/replyMailConstants.js` | `api/v2/managements/client_emails#index` | covered |
| ? | `/api/v2/managements/clients` | `src/v2/views/AccountSettings/basicSettingConstants.js` | `api/v2/managements/clients#index` | covered |
| ? | `/api/v2/managements/contact_forms/send` | `src/v2/views/LpChat/chatWindow/Constants.jsx` | `api/v2/managements/contact_forms#send_inquiry` | missing |
| ? | `/api/v2/managements/emails` | `src/v2/views/EmailSetting/constants.js` | `api/v2/managements/emails#index` | covered |
| GET | `/api/v2/managements/emails` | `src/v2/views/ScenarioSetting/hooks/useScenario.js` | `api/v2/managements/emails#index` | covered |
| ? | `/api/v2/managements/emails/:param/send_email` | `src/v2/views/LpChat/chatWindow/Constants.jsx` | `api/v2/managements/emails#send_email` | missing |
| ? | `/api/v2/managements/file` | `src/v2/views/FileManagement/constants.js` | `api/v2/managements/file#index` | covered |
| GET | `/api/v2/managements/file` | `src/v2/views/ScenarioSetting/FileReferencePopup.jsx` | `api/v2/managements/file#index` | covered |
| POST | `/api/v2/managements/file` | `src/v2/views/ScenarioSetting/hooks/useScenarioMessageActions.js` | `api/v2/managements/file#create` | covered |
| ? | `/api/v2/managements/file/upload` | `src/v2/views/FileManagement/constants.js` | `api/v2/managements/file#presinged_aws` | missing |
| POST | `/api/v2/managements/file/upload` | `src/v2/views/ScenarioSetting/hooks/useScenarioMessageActions.js` | `api/v2/managements/file#presinged_aws` | missing |
| ? | `/api/v2/managements/get_client_with_name` | `src/v2/views/AccountSettings/replyMailConstants.js` | `api/v2/managements/clients#get_client_with_name` | covered |
| ? | `/api/v2/managements/get_list_chatbot_by_client` | `src/v2/views/Payment/paymentConstants.js` | `api/v2/managements/chatbots#get_list_chatbot_by_client` | missing |
| ? | `/api/v2/managements/get_list_scenario_by_client` | `src/v2/views/Report/constants.js` | `api/v2/managements/scenarios#get_list_scenario_by_client` | missing |
| ? | `/api/v2/managements/history_click_urls` | `src/v2/views/LpChat/chatWindow/bubbles/UserMessage.jsx` | `api/v2/managements/history_click_urls#index` | covered |
| ? | `/api/v2/managements/order_confirm_message_templates` | `src/v2/views/OrderConfirmTemplate/constants.js` | `api/v2/managements/order_confirm_message_templates#index` | covered |
| ? | `/api/v2/managements/payment_histories` | `src/v2/views/clientPaymentDetailConstants.js` | `api/v2/managements/payment_histories#create` | covered |
| ? | `/api/v2/managements/plans` | `src/v2/views/ClientManagement/constants.js` | `api/v2/managements/plans#index` | covered |
| ? | `/api/v2/managements/push_message_histories` | `src/v2/views/PushMessage/constants.js` | `api/v2/managements/push_message_histories#index` | covered |
| ? | `/api/v2/managements/push_messages` | `src/v2/views/PushMessage/constants.js` | `api/v2/managements/push_messages#index` | covered |
| ? | `/api/v2/managements/scenario_templates` | `src/v2/views/ScenarioSetting/constants.js` | `api/v2/managements/scenario_templates#index` | covered |
| ? | `/api/v2/managements/scenario_templates/:param/conversation` | `src/v2/views/ScenarioSetting/hooks/useScenario.js` | `api/v2/managements/scenario_templates#detail_conversation` | missing |
| ? | `/api/v2/managements/selenium_results` | `src/v2/views/BotOrders/constants.js` | `api/v2/managements/selenium_results#index` | covered |
| ? | `/api/v2/managements/sms_templates` | `src/v2/views/PushMessage/constants.js` | `api/v2/managements/sms_templates#index` | covered |
| ? | `/api/v2/managements/subsc_store_api_configurations/test_connection` | `src/v2/views/ClientManagement/constants.js` | `api/v2/managements/subsc_store/api_configurations#test_connection_payload` | covered |
| ? | `/api/v2/managements/subsc_store_orders` | `src/v2/views/SubscStoreOrders/constants.js` | `api/v2/managements/subsc_store/orders#index` | missing |
| ? | `/api/v2/managements/system_settings` | `src/v2/views/ClientManagement/constants.js` | `api/v2/managements/system_settings#show` | missing |
| ? | `/api/v2/managements/user_chatbots` | `src/v2/views/AccountSettings/addSubUserConstants.js` | `api/v2/managements/user_chatbots#index` | covered |
| ? | `/api/v2/managements/users` | `src/v2/views/AccountSettings/basicSettingConstants.js` | `api/v2/managements/users#index` | covered |
| ? | `/api/v2/payment_managements/payment_gateways` | `src/v2/views/Payment/gatewayFormConstants.js` | `api/v2/payment_managements/payment_gateways#index` | covered |
| ? | `/api/v2/payment_managements/payment_managements` | `src/v2/views/Payment/paymentConstants.js` | `` | covered |
| ? | `/api/v2/prefectures` | `src/v2/views/LpChat/chatWindow/Constants.jsx` | `api/v2/prefectures#index` | covered |
| GET | `/api/v2/prefectures` | `src/v2/views/ScenarioSetting/hooks/useScenario.js` | `api/v2/prefectures#index` | covered |
| ? | `/api/v2/refresh_token` | `src/v2/api/constants.js` | `api/v2/tokens#create` | covered |
| ? | `/api/v2/scenario_users/entry` | `src/v2/views/LpChat/chatWindow/Constants.jsx` | `api/v2/scenario_users/scenario_users#entry` | covered |
| ? | `/api/v2/scenario_users/scenario_user_responses` | `src/v2/views/LpChat/chatWindow/Constants.jsx` | `api/v2/scenario_users/scenario_user_responses#create` | covered |
| ? | `/api/v2/scenario_users/scenario_user_responses/change_order_items` | `src/v2/views/LpChat/chatWindow/Constants.jsx` | `api/v2/scenario_users/scenario_user_responses#change_order_items` | covered |
| ? | `/api/v2/scenario_users/scenario_user_responses/confirm_order` | `src/v2/views/LpChat/chatWindow/Constants.jsx` | `api/v2/scenario_users/scenario_user_responses#confirm_order` | covered |
| ? | `/api/v2/scenario_users/scenario_user_responses/create_order` | `src/v2/views/LpChat/chatWindow/Constants.jsx` | `api/v2/scenario_users/scenario_user_responses#create_order` | covered |
| ? | `/api/v2/scenario_users/scenario_user_responses/payment_config` | `src/v2/views/LpChat/chatWindow/Constants.jsx` | `api/v2/scenario_users/scenario_user_responses#payment_config` | covered |
| ? | `/api/v2/scenario_users/scenario_user_responses/selenium_results` | `src/v2/views/LpChat/chatWindow/Constants.jsx` | `api/v2/scenario_users/scenario_user_responses#selenium_results` | covered |
| ? | `/api/v2/scenario_users/scenario_user_responses/token_failures` | `src/v2/views/LpChat/chatWindow/Constants.jsx` | `api/v2/scenario_users/scenario_user_responses#token_failures` | covered |
| ? | `/api/v2/scenario_users/scenario_user_responses/zeus_config` | `src/v2/views/LpChat/chatWindow/Constants.jsx` | `api/v2/scenario_users/scenario_user_responses#zeus_config` | covered |
| ? | `/api/v2/scenario_users/scenario_user_responses_message` | `src/v2/views/LpChat/chatWindow/Constants.jsx` | `api/v2/scenario_users/scenario_user_responses_message#create` | covered |
| ? | `/api/v2/scenario_users/scenario_user_responses_status` | `src/v2/views/LpChat/chatWindow/Constants.jsx` | `api/v2/scenario_users/scenario_user_responses_status#update` | covered |
| ? | `/api/v2/scenario_users/tracking` | `src/v2/views/LpChat/chatWindow/Constants.jsx` | `api/v2/scenario_users/scenario_users#tracking` | covered |
| POST | `/api/v2/shopify/cart_create` | `src/v2/views/LpChat/utils/ShopifyUtils.js` | `api/v2/shopify/carts#cart_create` | missing |
| GET | `/api/v2/shopify/product_variants` | `src/v2/views/ScenarioSetting/ShopifyReferencePopup.jsx` | `api/v2/shopify/carts#product_variants` | covered |
| ? | `/api/v2/sign_in` | `src/v2/api/constants.js` | `api/v2/sessions#create` | covered |
| ? | `/api/v2/towns` | `src/v2/views/LpChat/chatWindow/Constants.jsx` | `api/v2/prefectures#get_towns` | missing |
| ? | `/api/v2/users/registrations` | `src/v2/views/UserManagement/constants.js` | `api/v2/users/registrations#index` | missing |
| PUT/POST | `api/v1/managements/chatbots/:id/design_settings` | `src/v2/views/DesignSetting/api.js` | `` | v1-only |

## Known gaps

- Design Setting still uses **v1** design_settings.
- Instagram CRM / message_bags BE routes not called from `src/v2` admin.

## Refresh

```bash
docker exec -w /myapp instagram_chatbot_api bundle exec rails routes -g api/v2 > /tmp/be_v2_routes.txt
python3 EC-ChatBot-Backend/scripts/generate_api_v2_fe_be_contract.py
```
