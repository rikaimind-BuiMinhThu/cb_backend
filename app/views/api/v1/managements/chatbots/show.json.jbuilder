json.code 1
json.data do
  json.merge! @chatbot.as_json
  json.owner_name @chatbot.try(:owner_name)
  json.client_cart_system @chatbot.user&.client&.cart_system
end
