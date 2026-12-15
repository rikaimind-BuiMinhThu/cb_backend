class Api::V2::Managements::ChatLogController < ApplicationController
  include ::Api::V2::RendersResult
  include ::Api::V2::ChatbotAuthorization

  def index
    return render_result(::Api::V2::Result.forbidden) unless allowed_admin_roles?

    render_result(
      ::Api::V2::ChatLogs::Index.call(
        bot_id: params[:bot_id],
        sc_id: params[:sc_id],
        date: params[:date],
        start_date: params[:start_date],
        end_date: params[:end_date]
      )
    )
  end

  def show
    return render_result(::Api::V2::Result.forbidden) unless allowed_admin_roles?

    render_result(
      ::Api::V2::ChatLogs::Show.call(
        sc_id: params[:sc_id],
        user_id: params[:user_id],
        start_date: params[:start_date],
        end_date: params[:end_date]
      )
    )
  end

  def statistic
    render_result(::Api::V2::ChatLogs::Statistic.call(params: params))
  end
end
