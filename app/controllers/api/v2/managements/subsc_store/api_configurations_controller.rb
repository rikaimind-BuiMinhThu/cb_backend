class Api::V2::Managements::SubscStore::ApiConfigurationsController < ApplicationController
  include ::Api::V2::RendersResult

  skip_before_action :verify_authenticity_token
  before_action :set_client, only: [:test_connection, :catalog, :refresh_catalog, :usage]
  before_action :set_configuration, only: [:catalog, :refresh_catalog, :usage]

  def test_connection
    return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.not_have_permission"))) unless permitted_for_client?

    credentials = ::Api::V2::SubscStore::ResolveCredentials.call(params: params, client: @client)
    render_result(::Api::V2::SubscStore::TestConnection.call(credentials: credentials, client_id: @client&.id))
  end

  def test_connection_payload
    return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.not_have_permission"))) unless permitted_for_payload_test?

    credentials = ::Api::V2::SubscStore::ResolveCredentials.call(params: params, client: nil)
    render_result(::Api::V2::SubscStore::TestConnection.call(credentials: credentials, client_id: nil))
  end

  def catalog
    return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.not_have_permission"))) unless permitted_for_client?
    return if performed?

    render_result(::Api::V2::Result.ok(data: catalog_payload))
  end

  def refresh_catalog
    return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.not_have_permission"))) unless permitted_for_client?
    return if performed?

    render_result(::Api::V2::SubscStore::RefreshCatalog.call(configuration: @configuration, client_id: @client&.id))
  end

  def usage
    return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.not_have_permission"))) unless permitted_for_client?
    return if performed?

    render_result(::Api::V2::Result.ok(data: @configuration.usage_summary))
  end

  private

  def catalog_payload
    @configuration.cached_catalog.merge(
      "configuration" => {
        "id" => @configuration.id,
        "name" => @configuration.name,
        "shop_url" => @configuration.shop_url
      },
      "catalog_fetched_at" => @configuration.catalog_fetched_at
    )
  end

  def set_client
    @client = Client.find_by(id: params[:client_id])
    render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.not_found"))) if @client.blank?
  end

  def set_configuration
    return if performed?

    @configuration = @client.subsc_store_api_configurations.find_by(id: params[:id])
    return if @configuration.present?

    render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.not_found")))
  end

  def permitted_for_client?
    return false if @client.blank?
    return true if current_user.admin_deel?

    current_user.admin_client? && @client.id == current_user.client_id
  end

  def permitted_for_payload_test?
    current_user.admin_deel? || current_user.admin_client?
  end

end

