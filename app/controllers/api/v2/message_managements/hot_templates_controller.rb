class Api::V2::MessageManagements::HotTemplatesController < ApplicationController
  include ::Api::V2::RendersResult

  skip_before_action :verify_authenticity_token

  def index
    hot_templates = HotTemplate.joins(:message_group).select("hot_templates.*, message_groups.group_name")
    render_result(::Api::V2::Result.ok(data: hot_templates))
  end

  def create
    return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.not_have_permission"))) unless current_user.admin_deel?

    render_result(::Api::V2::HotTemplates::Save.create(template_attributes: hot_template_params))
  end

  def update
    return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.not_have_permission"))) unless current_user.admin_deel?

    hot_template = HotTemplate.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_hot_template"))) if hot_template.blank?

    render_result(::Api::V2::HotTemplates::Save.update(hot_template: hot_template, template_attributes: hot_template_params))
  end

  def destroy
    return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.not_have_permission"))) unless current_user.admin_deel?

    hot_template = HotTemplate.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.cannot_find_hot_template"))) if hot_template.blank?

    if hot_template.destroy
      render_result(::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success_2")))
    else
      render_result(::Api::V2::Result.unprocessable(message: I18n.t("api.v2.messages.something_went_wrong_2")))
    end
  end

  private

  def hot_template_params
    params.require(:hot_template).permit(:title, :description, :message_group_id)
  end
end
