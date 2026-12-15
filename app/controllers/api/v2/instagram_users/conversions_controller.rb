class Api::V2::InstagramUsers::ConversionsController < ApplicationController
  include ::Api::V2::RendersResult

  skip_before_action :permision, only: [:create]
  skip_before_action :verify_authenticity_token

  def index
    return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.not_have_permission"))) unless current_user.admin_deel? || current_user.admin_client?

    stats = ::Api::V2::InstagramUsers::ConversionStats.call(
      current_user: current_user,
      begin_date: params[:begin_date],
      end_date: params[:end_date]
    )
    @live_instagram_user_count = stats[:live_instagram_user_count]
    @story_instagram_user_count = stats[:story_instagram_user_count]
    @dm_instagram_user_count = stats[:dm_instagram_user_count]
    @live_instagram_message_count = stats[:live_instagram_message_count]
    @story_instagram_message_count = stats[:story_instagram_message_count]
    @dm_instagram_message_count = stats[:dm_instagram_message_count]
    @live_conversion_count = stats[:live_conversion_count]
    @story_conversion_count = stats[:story_conversion_count]
    @dm_conversion_count = stats[:dm_conversion_count]
  end

  def show
    instagram_user = InstagramUser.find_by(id: params[:id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.not_found"))) if instagram_user.blank?
    unless current_user.admin_deel? || (current_user.admin_client? && instagram_user.instagram_account == current_user.instagram_account)
      return render_result(::Api::V2::Result.forbidden(message: I18n.t("api.v2.messages.not_have_permission")))
    end

    @conversion_count = instagram_user.conversions.count
    @instagram_message_count = instagram_user.chatbot_usages.count
  end

  def create
    instagram_user = InstagramUser.find_by(id: params[:instagram_user_id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.not_found"))) if instagram_user.blank?

    message_bag = MessageBag.find_by(id: params[:message_bag_id])
    return render_result(::Api::V2::Result.not_found(message: I18n.t("api.v2.messages.not_found"))) if message_bag.blank?

    conversion = Conversion.new(
      instagram_user: instagram_user,
      user_name: instagram_user.username,
      user_source: instagram_user.start_chatbot_in,
      conversion_at: Time.current,
      message_bag_id: message_bag.id
    )
    return render_result(::Api::V2::Result.ok(message: I18n.t("api.v2.messages.success"))) if conversion.save

    render_result(
      ::Api::V2::Result.unprocessable(
        message: conversion.errors.full_messages.join(", "),
        errors: conversion.errors.full_messages
      )
    )
  end
end
