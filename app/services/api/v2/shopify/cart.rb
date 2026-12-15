module Api
  module V2
    module Shopify
      class Cart
        def self.call(action:, current_user:, params:)
          svc = new(current_user: current_user, params: params)
          case action.to_sym
          when :product_variants then svc.product_variants
          when :product_variant then svc.product_variant
          when :cart_create then svc.cart_create
          when :cart_lines_add then svc.cart_lines_add
          else
            ::Api::V2::Result.bad_request(message: I18n.t("api.v2.messages.unknown_action"))
          end
        end

        def initialize(current_user:, params:)
          @current_user = current_user
          @params = params
          @client = nil
          @user = nil
          @scenario = nil
        end

        def product_variants
          setup = set_admin_client
          return setup if setup.is_a?(::Api::V2::Result)

          cursor = @params[:cursor]
          num_products = 10

          query = <<~QUERY
            query ($numProducts: Int!, $cursor: String) {
              productVariants(first: $numProducts, after: $cursor) {
                pageInfo {
                  hasNextPage
                  endCursor
                }
                edges {
                  node {
                    id
                    price
                    displayName
                    availableForSale
                    inventoryQuantity
                    product {
                      id
                      description
                      onlineStoreUrl
                    }
                  }
                }
              }
            }
          QUERY
          with_shopify_retry do
            response = @client.query(query:, variables: {
              numProducts: num_products,
              cursor: cursor,
            })
            handle_response(response)
          end
        end

        def product_variant
          id = @params[:id]

          if id.present?
            query = <<~QUERY
              query {
                productVariant(id: "#{id}") {
                  id
                  price
                  displayName
                  availableForSale
                  inventoryQuantity
                  product {
                    id
                    description
                    onlineStoreUrl
                  }
                }
              }
            QUERY

            setup = set_admin_client
            return setup if setup.is_a?(::Api::V2::Result)

            with_shopify_retry do
              response = @client.query(query:)
              handle_response(response)
            end
          else
            ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.missing_parameter_id"))
          end
        end

        def cart_create
          setup = set_storefront_client
          return setup if setup.is_a?(::Api::V2::Result)

          uuid = @params["uuid"] || ""
          email = @params["email"] || ""
          phone = @params["phone"] || ""
          first_name = @params["first_name"] || ""
          last_name = @params["last_name"] || ""
          lines = @params["lines"] || []
          attributes = @params["attributes"] || []
          zip = @params["zip"] || ""
          province = @params["province"] || ""
          city = @params["city"] || ""
          address1 = @params["address1"] || ""
          address2 = @params["address2"] || ""

          query = <<~GRAPHQL
            mutation cartCreate($cartInput: CartInput!) {
              cartCreate(input: $cartInput) {
                cart {
                  id
                  createdAt
                  updatedAt
                  lines(first: 10) {
                    edges {
                      node {
                        id
                        merchandise {
                          ... on ProductVariant {
                            id
                            title
                            product {
                              title
                            }
                          }
                        }
                      }
                    }
                  }
                  buyerIdentity {
                    email
                    phone
                    deliveryAddressPreferences {
                      ... on MailingAddress {
                        zip
                        city
                        province
                        provinceCode
                        countryCodeV2
                        address1
                        address2
                        firstName
                        lastName
                        name
                        formattedArea
                        phone
                      }
                    }
                  }
                  checkoutUrl
                  totalQuantity
                  cost {
                    totalAmount {
                      amount
                      currencyCode
                    }
                    subtotalAmount {
                      amount
                      currencyCode
                    }
                    totalTaxAmount {
                      amount
                      currencyCode
                    }
                    totalDutyAmount {
                      amount
                      currencyCode
                    }
                  }
                }
              }
            }
          GRAPHQL

          with_shopify_retry do
            response = @client.query(query:, variables: {
              cartInput: {
                lines: lines,
                attributes: attributes,
                buyerIdentity: {
                  email: email,
                  countryCode: "JP",
                  deliveryAddressPreferences: {
                      deliveryAddress: {
                        country: "JP",
                        firstName: first_name,
                        lastName: last_name,
                        zip: zip,
                        province: province,
                        city: city,
                        address1: address1,
                        address2: address2,
                        phone: phone
                      }
                    }
                }
              }
            })

            if response.code == 200 && response.body["data"] && response.body["data"]["cartCreate"] && response.body["data"]["cartCreate"]["cart"] && response.body["data"]["cartCreate"]["cart"]["id"]
              cart_id = response.body["data"]["cartCreate"]["cart"]["id"]
              cart_system = CartSystem.new(cart_token: cart_id, uid: uuid, user_id: @user.id)
              if cart_system.save
                shopify_logger.info "[CartCreate] SUCCESS: #{cart_id}"
              end
            else
              shopify_logger.error "[CartCreate] FAILED. Status: #{response.code}"
            end

            handle_response(response)
          end
        rescue ShopifyAPI::Errors::HttpResponseError => e
          shopify_logger.error "[CartCreate] FATAL. Status: #{e.code}, Msg: #{e.message}"
          ::Api::V2::Result.new(body: { message: e.message }, status: e.code || 500)
        rescue StandardError => e
          shopify_logger.error "[CartCreate] ERROR. Msg: #{e.message}"
          ::Api::V2::Result.new(body: { message: e.message }, status: :internal_server_error)
        end

        def cart_lines_add
          setup = set_storefront_client
          return setup if setup.is_a?(::Api::V2::Result)

          cart_id = @params["cart_id"] || ""
          lines = @params["lines"] || []

          cart_system = CartSystem.new(cart_token: cart_id, uid: @params[:uuid], user_id: @user.id)
          cart_system.save

          query = <<~GRAPHQL
            mutation cartLinesAdd($cartId: ID!, $lines: [CartLineInput!]!) {
              cartLinesAdd(cartId: $cartId, lines: $lines) {
                cart {
                  id
                  createdAt
                  updatedAt
                  lines(first: 10) {
                    edges {
                      node {
                        id
                        merchandise {
                          ... on ProductVariant {
                            id
                          }
                        }
                      }
                    }
                  }
                  buyerIdentity {
                    email
                    phone
                    deliveryAddressPreferences {
                      ... on MailingAddress {
                        address1
                        address2
                        city
                        provinceCode
                        countryCodeV2
                        zip
                        firstName
                        lastName
                        name
                      }
                    }
                  }
                  attributes {
                    key
                    value
                  }
                  checkoutUrl
                  totalQuantity
                  cost {
                    totalAmount {
                      amount
                      currencyCode
                    }
                    subtotalAmount {
                      amount
                      currencyCode
                    }
                    totalTaxAmount {
                      amount
                      currencyCode
                    }
                    totalDutyAmount {
                      amount
                      currencyCode
                    }
                  }
                }
              }
            }
          GRAPHQL

          with_shopify_retry do
            response = @client.query(query:, variables: {
              cartId: cart_id,
              lines: lines
            })
            handle_response(response)
          end
        end

        private

        def set_admin_client(force_refresh: false)
          @user = User.find(@current_user.id)
          client = Client.find(@user.client_id)
          shop_name = client.shop_url.presence || Rails.application.secrets.shop_name
          begin
            access_token = Shopify::AuthService.fetch_access_token(client, force_refresh: force_refresh)
          rescue StandardError => e
            shopify_logger.error "[AdminClient] FATAL. Msg: #{e.message}"
            return ::Api::V2::Result.new(body: { message: e.message }, status: :unauthorized)
          end

          session = ShopifyAPI::Auth::Session.new(
            shop: shop_name,
            access_token: access_token
          )
          @client = ShopifyAPI::Clients::Graphql::Admin.new(session: session)
          nil
        end

        def set_storefront_client(force_refresh: false)
          @scenario = Scenario.find_by_id(@params[:scenario_id])
          @user = @scenario.chatbot&.user
          client = Client.find(@user.client_id)
          shop_name = client.shop_url.presence || Rails.application.secrets.shop_name

          begin
            storefront_access_token = Shopify::AuthService.fetch_storefront_token(client, force_refresh: force_refresh)
          rescue StandardError => e
            shopify_logger.error "[StorefrontClient] FATAL. Msg: #{e.message}"
            return ::Api::V2::Result.new(body: { message: e.message }, status: :unauthorized)
          end

          @client = ShopifyAPI::Clients::Graphql::Storefront.new(
            shop_name,
            public_token: storefront_access_token
          )
          nil
        end

        def handle_response(response)
          if response.code == 200
            if response.body["data"]
              return ::Api::V2::Result.ok(message: I18n.t("api.v2.messages.successfully"), data: response.body["data"])
            end

            ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.error"), errors: response.body["errors"])
          else
            ::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.failed"))
          end
        end

        def shopify_logger
          Shopify::AuthService.shopify_logger
        end

        def detect_device(user_agent)
          case user_agent
          when /Mobile|Android|iPhone|iPod/i
            "smartphone_conversion"
          when /iPad|Tablet/i
            "tablet_conversion"
          else
            "pc_conversion"
          end
        end

        def with_shopify_retry
          retry_count = 0
          begin
            yield
          rescue ShopifyAPI::Errors::HttpResponseError => e
            if e.code == 401 && retry_count < 1
              retry_count += 1
              shopify_logger.warn "[Shopify] 401 Detected. Force refreshing token..."
              set_admin_client(force_refresh: true)
              retry
            else
              raise e
            end
          end
        end
      end
    end
  end
end