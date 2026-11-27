class Api::V1::Managements::SubscStoreApiConfigurationsController < ApplicationController
  skip_before_action :verify_authenticity_token
  before_action :set_client, only: [:test_connection]

  def test_connection
    return render json: { code: 2, message: "Not have permission" } unless permitted_for_client?

    run_connection_test(resolve_credentials_for_client)
  end

  def test_connection_payload
    return render json: { code: 2, message: "Not have permission" } unless permitted_for_payload_test?

    run_connection_test(resolve_credentials_from_params)
  end

  private

  def run_connection_test(credentials)
    if credentials.blank? || !credentials.complete?
      return render json: {
        code: 2,
        message: "ショップURL / クライアントID / クライアントシークレット を入力してください"
      }, status: :unprocessable_entity
    end

    token = SubscStore::Auth.new(credentials).access_token
    if token.present?
      render json: { code: 1, message: "接続に成功しました" }
    else
      render json: { code: 2, message: "接続に失敗しました" }, status: :unprocessable_entity
    end
  rescue SubscStore::Error => e
    Rails.logger.error(
      "[SubscStoreApiConfigurations#test_connection] client_id=#{@client&.id} error=#{e.class}: #{e.message}"
    )
    render json: { code: 2, message: e.message.presence || "接続に失敗しました" }, status: :unprocessable_entity
  rescue StandardError => e
    Rails.logger.error(
      "[SubscStoreApiConfigurations#test_connection] client_id=#{@client&.id} error=#{e.class}: #{e.message}"
    )
    render json: { code: 2, message: "接続に失敗しました" }, status: :unprocessable_entity
  end

  def set_client
    @client = Client.find_by(id: params[:client_id])
    render json: { code: 2, message: "Not found" }, status: :not_found if @client.blank?
  end

  def permitted_for_client?
    return false if @client.blank?
    return true if current_user.admin_deel?

    current_user.admin_client? && @client.id == current_user.client_id
  end

  def permitted_for_payload_test?
    current_user.admin_deel? || current_user.admin_client?
  end

  def resolve_credentials_for_client
    if params[:id].present? && params[:id].to_s != "test_connection"
      config = @client.subsc_store_api_configurations.find_by(id: params[:id])
      return config&.as_credentials if config.present?
    end

    resolve_credentials_from_params
  end

  def resolve_credentials_from_params
    SubscStore::Credentials.new(
      shop_url: params[:shop_url].presence || params.dig(:subsc_store_api_configuration, :shop_url),
      client_id: params[:api_client_id].presence || params.dig(:subsc_store_api_configuration, :api_client_id),
      client_secret: params[:api_client_secret].presence || params.dig(:subsc_store_api_configuration, :api_client_secret)
    )
  end
end
