class Api::V2::Managements::ChatLogController < ApplicationController
  def index
    return render json: {code: 2, message: "No permission"} unless ["admin_deel", "admin_client"].include?(current_user.role)
    begin
      scenarios = Scenario.where(chatbot_id: params[:bot_id])
      cloned_scenarios = []
      scenarios.each do |scenario|
        cloned_scenario = Scenario.new
        cloned_scenario.attributes = scenario.attributes.slice(*scenario.attribute_names)
        cloned_scenario.save
        cloned_scenarios << cloned_scenario
      end
      if(params[:sc_id].present?)
        scenarios = scenarios.where(id: params[:sc_id])
      end
      scenario_user_responses = ScenarioUserResponse.select(:scenario_id, :user_input_id, 'MAX(updated_at) as newest')
                                        .where(scenario_id: scenarios.map(&:id))
                                        .group(:scenario_id, :user_input_id)
                                        .order('newest DESC')
      if(params[:date].present?)
        scenario_user_responses = scenario_user_responses.where('DATE(created_at) = ? ',params[:date].to_date)
      end
      if(params[:start_date].present?)
        scenario_user_responses = scenario_user_responses.where('DATE(created_at) >= ? ',params[:start_date].to_date)
      end
      if(params[:end_date].present?)
        scenario_user_responses = scenario_user_responses.where('DATE(created_at) <= ? ',params[:end_date].to_date)
      end

      grouped_responses = ChatLog.new(scenario_user_responses).get_grouped_response

      render json: { code: 1, scenarios: cloned_scenarios, chats: grouped_responses }
    rescue Exception => e
      Rails.logger.error("Api::V2::Managements::ChatLogController#index failed bot_id=#{params[:bot_id]} error=#{e.class}: #{e.message}")
      return render json: { code: 2, message: e }
    end
  end

  def show
    return render json: {code: 2, message: "No permission"} unless ["admin_deel", "admin_client"].include?(current_user.role)
    if(params[:sc_id].blank? || params[:user_id].blank?)
      return render json: { code: 2, message: "Missing scenario_id or user_id" }
    end
    begin
      scenario_user_responses = ScenarioUserResponse.where(scenario_id: params[:sc_id], user_input_id: params[:user_id])
                                .order('created_at ASC')
      if(params[:start_date].present?)
        scenario_user_responses = scenario_user_responses.where('DATE(created_at) >= ? ',params[:start_date].to_date)
      end
      if(params[:end_date].present?)
        scenario_user_responses = scenario_user_responses.where('DATE(created_at) <= ? ',params[:end_date].to_date)
      end
      render json: {
        code: 1,
        conversations: scenario_user_responses,
        tracking: tracking_payload(params[:sc_id], params[:user_id])
      }
    rescue Exception => e
      Rails.logger.error("Api::V2::Managements::ChatLogController#show failed sc_id=#{params[:sc_id]} user_id=#{params[:user_id]} error=#{e.class}: #{e.message}")
      return render json: { code: 2, message: e }
    end
  end

  def statistic
    result = Api::V2::ChatLogs::Statistic.new(params: params).call
    render json: result.body, status: result.status
  end

  private

  def tracking_payload(scenario_id, user_input_id)
    row = ScenarioUser.find_by(scenario_id: scenario_id, user_input_id: user_input_id)
    return nil unless row

    {
      device: row.device,
      ip_address: row.ip_address,
      user_agent: row.user_agent,
      browser: row.browser,
      country: row.country,
      city: row.city,
      referer: row.referer,
      page_url: row.page_url,
    }
  end

  def parse_date(date_str)
    Date.parse(date_str) rescue nil
  end
end
