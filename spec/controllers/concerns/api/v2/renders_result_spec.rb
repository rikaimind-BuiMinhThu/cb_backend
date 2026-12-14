require "rails_helper"

RSpec.describe Api::V2::RendersResult, type: :controller do
  controller(ApplicationController) do
    include Api::V2::RendersResult

    skip_before_action :permision

    def ok_action
      render_result(Api::V2::Result.ok(message: "Success"))
    end

    def empty_action
      render_result(Api::V2::Result.no_content)
    end

    def forbidden_action
      render_result(Api::V2::Result.forbidden(message: "Nope"))
    end
  end

  before do
    routes.draw do
      get "ok_action" => "anonymous#ok_action"
      get "empty_action" => "anonymous#empty_action"
      get "forbidden_action" => "anonymous#forbidden_action"
    end
  end

  it "renders json body and status for ok results" do
    get :ok_action

    expect(response).to have_http_status(:ok)
    body = JSON.parse(response.body)
    expect(body["message"]).to eq("Success")
    expect(body).not_to have_key("code")
  end

  it "returns head with no body for no_content" do
    get :empty_action

    expect(response).to have_http_status(:no_content)
    expect(response.body).to be_blank
  end

  it "renders forbidden without a code key" do
    get :forbidden_action

    expect(response).to have_http_status(:forbidden)
    body = JSON.parse(response.body)
    expect(body["message"]).to eq("Nope")
    expect(body).not_to have_key("code")
  end
end
