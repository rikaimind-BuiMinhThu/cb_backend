class Api::V2::Analytics::ChatbotUsagesController < ApplicationController
  include ::Api::V2::RendersResult

  def show
    render_result(
      ::Api::V2::Analytics::ChatbotUsage.call(
        current_user: current_user,
        kind: params[:id],
        begin_date: params[:begin_date],
        end_date: params[:end_date],
        page: params[:page],
        client_name: params[:client_name]
      )
    )
  end
end
