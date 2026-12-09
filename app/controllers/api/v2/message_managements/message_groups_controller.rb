class Api::V2::MessageManagements::MessageGroupsController < ApplicationController
  include Api::V2::RendersResult

  skip_before_action :verify_authenticity_token

  def index
    message_groups = MessageGroup.where(user_id: current_user.id)
    total = message_groups.length
    message_groups = message_groups.page(params[:page])
    render_result(Api::V2::Result.ok(data: message_groups, total: total))
  end

  def create
    if MessageGroup.find_by(group_name: message_group_params[:group_name], user_id: current_user.id)
      return render_result(Api::V2::Result.unprocessable(message: "Message group name has unique."))
    end

    message_group = MessageGroup.create(group_name: message_group_params[:group_name], user_id: current_user.id)
    render_result(Api::V2::Result.ok(data: message_group))
  end

  def show
    message_group = MessageGroup.find_by(id: params[:id])
    return render_result(Api::V2::Result.not_found(message: "Cannot find message group")) if message_group.blank?
    return render_result(Api::V2::Result.forbidden(message: "User can't permission")) if message_group.user_id != current_user.id

    message_bags = MessageBag.where(message_group: message_group)
    render_result(Api::V2::Result.ok(data: { message_group: message_group, message_bags: message_bags }))
  end

  def update
    message_group = MessageGroup.find_by(id: params[:id])
    return render_result(Api::V2::Result.not_found(message: "Cannot find message group")) if message_group.blank?
    return render_result(Api::V2::Result.forbidden(message: "User can't permission")) if message_group.user_id != current_user.id
    return render_result(Api::V2::Result.ok(data: message_group)) if message_group_params[:group_name] == message_group.group_name
    if MessageGroup.find_by(group_name: message_group_params[:group_name], user_id: current_user.id)
      return render_result(Api::V2::Result.unprocessable(message: "Message group name has unique."))
    end

    message_group.update(message_group_params)
    render_result(Api::V2::Result.ok(data: message_group))
  end

  def destroy
    message_group = MessageGroup.find_by(id: params[:id])
    return render_result(Api::V2::Result.not_found(message: "メッセージグループが見つかりません。")) if message_group.blank?
    return render_result(Api::V2::Result.forbidden(message: "権限がありません。")) if message_group.user_id != current_user.id

    reason = MessageGroupForm.new(message_group, current_user).delete_block_reason
    return render_result(Api::V2::Result.unprocessable(message: reason)) if reason.present?

    if message_group.destroy
      render_result(Api::V2::Result.ok(message: "Success!"))
    else
      render_result(Api::V2::Result.unprocessable(message: "削除に失敗しました。"))
    end
  end

  def copy
    message_group = MessageGroup.find_by(id: params[:id])
    return render_result(Api::V2::Result.not_found(message: "Cannot find message group")) if message_group.blank?
    if message_group.user_id != current_user.id && HotTemplate.find_by(message_group: message_group).blank?
      return render_result(Api::V2::Result.forbidden(message: "User can't permission"))
    end

    render_result(Api::V2::MessageGroups::Copy.call(message_group: message_group, user_id: current_user.id))
  end

  def export_csv
    @message_group = MessageGroup.find_by(id: params[:id])
    return render_result(Api::V2::Result.not_found(message: "Cannot find message group")) if @message_group.blank?
    if @message_group.user_id != current_user.id && !current_user.admin_deel?
      return render_result(Api::V2::Result.forbidden(message: "User can't permission"))
    end

    instagram_user_group_ids = ChatbotUsage.joins(:chatbot_usage_groups)
                                           .where("message_group_id = ?", @message_group.id)
                                           .group(:instagram_user_id)
                                           .pluck(:instagram_user_id)
    @instagram_users = InstagramUser.where(id: instagram_user_group_ids)
  end

  def data_analyst
    return render_result(Api::V2::Result.not_found(message: "Cannot find message group")) if current_user.client?

    begin_date = params[:begin_date].to_datetime.at_beginning_of_day if params[:begin_date].present?
    end_date = params[:end_date].to_datetime.at_end_of_day if params[:end_date].present?
    query = {}
    query[:created_at_gteq] = begin_date if begin_date.present?
    query[:created_at_lteq] = end_date if end_date.present?
    if current_user.admin_deel?
      @message_groups = MessageGroup.ransack(query).result
      if params[:client_name].present?
        @message_groups = @message_groups.joins(user: :client).where("clients.name like ?", "%#{params[:client_name]}%")
      end
    elsif current_user.admin_client?
      @message_groups = MessageGroup.where(user_id: current_user.id).ransack(query).result
    end
    @total = @message_groups.length
    @message_groups = @message_groups.page(params[:page]).per(10)
  end

  private

  def message_group_params
    params.require(:message_group).permit(:group_name)
  end
end
