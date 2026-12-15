class Api::V2::Analytics::UsersController < ApplicationController
  include ::Api::V2::RendersResult

  def index
    render_result(
      ::Api::V2::Analytics::UserCounts.call(
        current_user: current_user,
        begin_date: params[:begin_date],
        end_date: params[:end_date]
      )
    )
  end
end
