class Api::V1::Managements::ClientsController < ApplicationController
  skip_before_action :verify_authenticity_token

  def create
    return render json: {code: 2, message: "No permission"} unless current_user.admin_deel?
    if Client.find_by_name(client_params[:name])
      render json: {:code => 2, message: "Client name has unique."}
      return
    end
    begin
      Client.transaction do
        User.transaction do
          @client = Client.new(client_create_params)
          if @client.save!
            @user = User.new(email: client_params[:email],
                            password: user_params[:password],
                            password_confirmation: user_params[:password_confirmation],
                            role: 'admin_client', client_id: @client.id)
            @user.save!
          end
        end
      end
    rescue ActiveRecord::RecordInvalid => e
      return render json: {code: 2, message: e.record.errors.full_messages}
    rescue Exception => e
      return render json: {code: 2, message: e}
    end
  end

  def index
    return render json: {code: 2, message: "No permission"} unless current_user.admin_deel?
    @conversion_begin_date = params[:conversion_begin_date].to_date.beginning_of_day rescue ''
    @conversion_end_date = params[:conversion_end_date].to_date.end_of_day rescue ''
    @clients = Client.ransack(name_or_address_cont: params[:name], plan_eq: params[:plan]).result
    @total = @clients.size
    status_orders = [Client.statuses[:active], Client.statuses[:trial], Client.statuses[:pause], Client.statuses[:ended]]
    date_conditions = ""
    if @conversion_begin_date.present?
      date_conditions = "#{date_conditions} AND orders.created_at >= '#{@conversion_begin_date}'"
    end 
    if @conversion_end_date.present?
      date_conditions = "#{date_conditions} AND orders.created_at <= '#{@conversion_end_date}'"
    end
    @clients = @clients.select(:id, :logo_url, :name, :plan, :price, :subscription_start_at,
                               :subscription_end_at, :address, :prefecture, :building_name,
                               :status, :municipality, :is_instagram, :is_web, :is_line, :is_tiktok,
                               :unit_price_instagram, :unit_price_web, :unit_price_line, :unit_price_tiktok,
                              "(SELECT COUNT(*) FROM orders WHERE orders.client_id = clients.id AND orders.bot_type = 0 #{date_conditions}) AS bot_cv_instagram",
                              "(SELECT COUNT(*) FROM orders WHERE orders.client_id = clients.id AND orders.bot_type = 1 #{date_conditions}) AS bot_cv_web",
                              "(SELECT COUNT(*) FROM orders WHERE orders.client_id = clients.id AND orders.bot_type = 2 #{date_conditions}) AS bot_cv_line",
                              "(SELECT COUNT(*) FROM orders WHERE orders.client_id = clients.id AND orders.bot_type = 3 #{date_conditions}) AS bot_cv_tiktok",
                              )
                       .order(Arel.sql("field(status, #{status_orders.join(',')})"), created_at: :desc)
                       .page(params[:page])
    # render json: {code: 1, data: {clients: clients, total: total}}
  end

  def show
    client = Client.find_by(id: params[:id])
    return render json: {code: 2, message: "Not have permission"} unless current_user.admin_deel? || (current_user.admin_client? && client.id == current_user.client_id)
    if client.present?
      data = client.as_json.except("reply_smtp_gmail_app_password", "extra_config", "mock_response").merge(
        reply_smtp_gmail: client.reply_smtp_gmail,
        has_reply_smtp_password: client.reply_smtp_gmail_app_password.present?,
        extra_config: client.extra_config_hash,
        mock_response: client.mock_response_hash,
        is_use_mock_response: client.is_use_mock_response
      )
      return render json: { code: 1, data: data }
    end
    render json: {code: 2, message: "Not found"}
  end

  def update
    client = Client.find_by(id: params[:id])
    return render json: {code: 2, message: "Not have permission"} unless current_user.admin_deel? || (current_user.admin_client? && client.id == current_user.client_id)
    return render json: {code: 2, message: "Data not found"} if client.blank?
    params[:client][:subscription_start_at] = params[:client][:subscription_start_at].to_time if params[:client][:subscription_start_at].present?
    params[:client][:subscription_end_at] = params[:client][:subscription_end_at].to_time if params[:client][:subscription_end_at].present?
    return render json: {code: 1, message: "Success"} if client.update(client_update_params)
    render json: {code: 2, message: client.errors.full_messages.presence || "Fail"}
  end

  def destroy
    return render json: {code: 2, message: "No permission"} unless current_user.admin_deel?
    client = Client.find_by(id: params[:id])
    return render json: {code: 1, message: "Success"} if client.destroy
    render json: {code: 2, message: "Fail"}
  end

  def get_client_with_name
    return render json: {code: 2, message: "Not have permission"} unless current_user.admin_deel?
    clients = Client.select(:id, :name)
    render json: {code: 1, data: clients}
  end

  private

  def client_params
    permitted = params.require(:client).permit(:name, :address, :phone_number, :status, :plan,
      :price, :subscription_start_at, :subscription_end_at, :is_instagram, :is_line,
      :is_tiktok, :is_web, :note, :enterprise_type, :enterprise_type_2, :department_name,
      :title, :responsible_person, :logo_url, :url, :zip_code, :prefecture,
      :municipality, :building_name, :email, :name_katakana, :responsible_person_katakana,
      :unit_price_instagram, :unit_price_web, :unit_price_line, :unit_price_tiktok, :cart_system,
      :shop_url, :client_id, :client_secret, :order_execution_mode, :is_use_mock_response,
      :reply_smtp_gmail, :reply_smtp_gmail_app_password, :lexica_max_chrome)
    if params[:client].key?(:extra_config)
      extra = params[:client][:extra_config]
      permitted[:extra_config] = extra.respond_to?(:to_unsafe_h) ? extra.to_unsafe_h : extra
    end
    if params[:client].key?(:mock_response)
      mock = params[:client][:mock_response]
      permitted[:mock_response] = mock.respond_to?(:to_unsafe_h) ? mock.to_unsafe_h : mock
    end
    permitted
  end

  def client_create_params
    clamp_lexica_max_chrome(strip_blank_reply_smtp_password(client_params))
  end

  def client_update_params
    permitted = strip_blank_reply_smtp_password(client_params)
    unless current_user.admin_deel?
      permitted = permitted.except(:lexica_max_chrome)
    end
    clamp_lexica_max_chrome(permitted)
  end

  def clamp_lexica_max_chrome(permitted)
    Lexica::ClientChromeLimit.clamp_permitted!(permitted)
  end

  def strip_blank_reply_smtp_password(permitted)
    if permitted[:reply_smtp_gmail_app_password].blank?
      permitted = permitted.except(:reply_smtp_gmail_app_password)
    end
    permitted
  end

  def user_params
    params.require(:user).permit(:password, :password_confirmation)
  end
end
