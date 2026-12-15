class Api::V2::Managements::ClientsController < ApplicationController
  include ::Api::V2::RendersResult

  skip_before_action :verify_authenticity_token

  def create
    return render_result(::Api::V2::Result.forbidden) unless current_user.admin_deel?
    if Client.find_by_name(client_params[:name])
      return render_result(::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.client_name_has_unique")))
    end

    render_result(
      ::Api::V2::Clients::Save.call(
        params: params,
        current_user: current_user,
        action: :create,
        client_params: client_params,
        user_params: user_params
      )
    )
  end

  def index
    return render_result(::Api::V2::Result.forbidden) unless current_user.admin_deel?

    result = ::Api::V2::Clients::Index.call(
      name: params[:name],
      plan: params[:plan],
      page: params[:page],
      conversion_begin_date: params[:conversion_begin_date],
      conversion_end_date: params[:conversion_end_date]
    )
    return render_result(result) unless result.success?

    @clients = result.body[:clients]
    @total = result.body[:total]
    @conversion_begin_date = begin
      params[:conversion_begin_date].to_date.beginning_of_day
    rescue StandardError
      ""
    end
    @conversion_end_date = begin
      params[:conversion_end_date].to_date.end_of_day
    rescue StandardError
      ""
    end
  end

  def show
    client = Client.find_by(id: params[:id])
    unless current_user.admin_deel? || (current_user.admin_client? && client&.id == current_user.client_id)
      return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.not_have_permission")))
    end
    return render_result(::Api::V2::Result.not_found) if client.blank?

    data = client.as_json.except("reply_smtp_gmail_app_password", "extra_config").merge(
      reply_smtp_gmail: client.reply_smtp_gmail,
      has_reply_smtp_password: client.reply_smtp_gmail_app_password.present?,
      extra_config: client.extra_config_hash,
      subsc_store_api_configurations: client.subsc_store_api_configurations.order(:id).map(&:as_admin_json)
    )
    render_result(::Api::V2::Result.ok(data: data))
  end

  def update
    client = Client.find_by(id: params[:id])
    unless current_user.admin_deel? || (current_user.admin_client? && client&.id == current_user.client_id)
      return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.not_have_permission")))
    end
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.data_not_found"))) if client.blank?

    params[:client][:subscription_start_at] = params[:client][:subscription_start_at].to_time if params[:client][:subscription_start_at].present?
    params[:client][:subscription_end_at] = params[:client][:subscription_end_at].to_time if params[:client][:subscription_end_at].present?

    render_result(
      ::Api::V2::Clients::Save.call(
        params: params,
        current_user: current_user,
        action: :update,
        client: client,
        client_params: client_params
      )
    )
  end

  def destroy
    return render_result(::Api::V2::Result.forbidden) unless current_user.admin_deel?

    client = Client.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found) if client.blank?

    if client.destroy
      render_result(::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success")))
    else
      render_result(::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.fail")))
    end
  end

  def get_client_with_name
    return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.not_have_permission"))) unless current_user.admin_deel?

    clients = Client.select(:id, :name)
    render_result(::Api::V2::Result.ok(data: clients))
  end

  private

  def client_params
    permitted = params.require(:client).permit(
      :name, :address, :phone_number, :status, :plan,
      :price, :subscription_start_at, :subscription_end_at, :is_instagram, :is_line,
      :is_tiktok, :is_web, :note, :enterprise_type, :enterprise_type_2, :department_name,
      :title, :responsible_person, :logo_url, :url, :zip_code, :prefecture,
      :municipality, :building_name, :email, :name_katakana, :responsible_person_katakana,
      :unit_price_instagram, :unit_price_web, :unit_price_line, :unit_price_tiktok, :cart_system,
      :shop_url, :client_id, :client_secret,
      :reply_smtp_gmail, :reply_smtp_gmail_app_password, :lexica_max_chrome,
      extra_config: {},
      subsc_store_api_configurations_attributes: [
        :id, :name, :shop_url, :api_client_id, :api_client_secret, :_destroy
      ]
    )
    permitted
  end

  def user_params
    params.require(:user).permit(:password, :password_confirmation)
  end
end
