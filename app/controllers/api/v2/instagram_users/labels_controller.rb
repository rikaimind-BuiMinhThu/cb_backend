class Api::V2::InstagramUsers::LabelsController < ApplicationController
  include Api::V2::RendersResult

  skip_before_action :verify_authenticity_token

  def create
    return render_result(Api::V2::Result.forbidden) unless current_user.admin_deel?

    label = InstagramUserLabel.new(label_params)
    label.is_admin_add = true
    return render_result(Api::V2::Result.ok(data: label)) if label.save

    render_result(Api::V2::Result.unprocessable(message: "Something went wrong!"))
  end

  def show
    label = InstagramUserLabel.find_by(id: params[:id])
    return render_result(Api::V2::Result.not_found(message: "Cannot find label")) if label.blank?

    render_result(Api::V2::Result.ok(data: label))
  end

  def update
    return render_result(Api::V2::Result.forbidden) unless current_user.admin_deel?

    label = InstagramUserLabel.find_by(id: params[:id])
    return render_result(Api::V2::Result.not_found(message: "Cannot find label")) if label.blank?

    if label.update(label_params)
      render_result(Api::V2::Result.ok(data: label))
    else
      render_result(Api::V2::Result.unprocessable(message: "Something went wrong!"))
    end
  end

  def destroy
    return render_result(Api::V2::Result.forbidden) unless current_user.admin_deel?

    label = InstagramUserLabel.find_by(id: params[:id])
    return render_result(Api::V2::Result.not_found(message: "Cannot find label")) if label.blank?

    if label.destroy
      render_result(Api::V2::Result.ok(message: "Success!"))
    else
      render_result(Api::V2::Result.unprocessable(message: "Something went wrong!"))
    end
  end

  private

  def label_params
    params.require(:label).permit(:name, :instagram_user_id)
  end
end
