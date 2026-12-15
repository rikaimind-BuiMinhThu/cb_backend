class Api::V2::Managements::HistoryClickUrlsController < ApplicationController
  include ::Api::V2::RendersResult

  skip_before_action :permision, only: [:create, :show]
  skip_before_action :verify_authenticity_token, only: [:create, :show]

  def index
    return if check_permission.blank?

    history_click_urls = HistoryClickUrl.select(:id, :num_of_click, :origin_url, :shorten_code)
                                        .where(chatbot_id: params[:chatbot_id])
    render_result(::Api::V2::Result.ok(data: history_click_urls))
  end

  def create
    render_result(
      ::Api::V2::HistoryClickUrls::Record.call(
        origin_url: history_click_url_params[:origin_url],
        chatbot_id: params[:chatbot_id],
        shorten_url: Settings.api.shorten_url
      )
    )
  end

  def show
    history_click_url = find_history_click_url
    return if history_click_url.blank?

    render_result(::Api::V2::Result.ok(origin_url: history_click_url.origin_url))
  end

  def destroy
    return if check_permission.blank?

    history_click_url = find_history_click_url(true)
    return if history_click_url.blank?
    return render_result(::Api::V2::Result.ok(message: history_click_url)) if history_click_url.destroy

    render_result(::Api::V2::Result.unprocessable(message: history_click_url.errors.full_messages.join(", "), errors: history_click_url.errors.full_messages))
  end

  private

  def history_click_url_params
    params.require(:history_click_url).permit(:origin_url)
  end

  def check_permission
    return true if current_user.admin_deel?

    render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.not_have_permission")))
    nil
  end

  def find_history_click_url(is_delete = false)
    history_click_url = if is_delete.present?
      HistoryClickUrl.find_by(id: params[:id])
    else
      HistoryClickUrl.find_by(shorten_code: params[:id])
    end
    if history_click_url.blank?
      render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.not_found_history_click_url")))
      return
    end

    history_click_url
  end
end
