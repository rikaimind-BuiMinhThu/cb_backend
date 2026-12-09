class Api::V2::Managements::PlansController < ApplicationController
  include Api::V2::RendersResult

  def create
    render_result(Api::V2::Result.unprocessable(message: "Function not available"))
  end

  def index
    return render_result(Api::V2::Result.forbidden(message: "No have permission")) unless current_user.admin_deel?

    render_result(Api::V2::Result.ok(data: Plan.all))
  end

  def show
    return render_result(Api::V2::Result.forbidden(message: "Not have permission")) unless current_user.admin_deel?

    plan = Plan.find_by(id: params[:id])
    return render_result(Api::V2::Result.ok(data: plan)) if plan.present?

    render_result(Api::V2::Result.not_found(message: "Not found"))
  end

  def update
    return render_result(Api::V2::Result.forbidden(message: "Not have permission")) unless current_user.admin_deel?

    plan = Plan.find_by(id: params[:id])
    return render_result(Api::V2::Result.not_found(message: "Data not found")) if plan.blank?
    return render_result(Api::V2::Result.ok(message: "Success")) if plan.update(plan_params)

    render_result(Api::V2::Result.unprocessable(message: "Fail"))
  end

  def destroy
    render_result(Api::V2::Result.unprocessable(message: "Function not available"))
  end

  private

  def plan_params
    params.require(:plan).permit(:description, :price)
  end
end
