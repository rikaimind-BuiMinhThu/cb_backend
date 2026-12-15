class Api::V2::Managements::PlansController < ApplicationController
  include ::Api::V2::RendersResult

  def create
    render_result(::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.function_not_available")))
  end

  def index
    return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.no_have_permission"))) unless current_user.admin_deel?

    render_result(::Api::V2::Result.ok(data: Plan.all))
  end

  def show
    return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.not_have_permission"))) unless current_user.admin_deel?

    plan = Plan.find_by(id: params[:id])
    return render_result(::Api::V2::Result.ok(data: plan)) if plan.present?

    render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.not_found")))
  end

  def update
    return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.not_have_permission"))) unless current_user.admin_deel?

    plan = Plan.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.data_not_found"))) if plan.blank?
    return render_result(::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success"))) if plan.update(plan_params)

    render_result(::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.fail")))
  end

  def destroy
    render_result(::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.function_not_available")))
  end

  private

  def plan_params
    params.require(:plan).permit(:description, :price)
  end
end
