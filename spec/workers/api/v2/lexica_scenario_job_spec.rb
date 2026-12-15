# frozen_string_literal: true

require "rails_helper"
require "ostruct"

RSpec.describe Api::V2::LexicaScenarioJob do
  class FakeResult
    attr_reader :attrs

    def initialize(overrides = {})
      @attrs = {
        result: "running",
        last_step_description: "queued",
        error_kind: nil,
        error_message: nil,
        end_time: nil,
        scenario_id: 101,
        user_input_id: "uid-chrome-slot-test",
        id: 55
      }.merge(overrides)
    end

    def update!(hash)
      @attrs.merge!(hash.transform_keys(&:to_sym))
    end

    def result
      @attrs[:result].to_s
    end

    def error_kind
      @attrs[:error_kind]
    end

    def last_step_description
      @attrs[:last_step_description]
    end

    def error_message
      @attrs[:error_message]
    end

    def end_time
      @attrs[:end_time]
    end

    def scenario_id
      @attrs[:scenario_id]
    end

    def id
      @attrs[:id]
    end

    def user_input_id
      @attrs[:user_input_id]
    end

    def running?
      result.to_s == "running"
    end

    def open?
      result.to_s == "open"
    end

    def append_rpa_step(_step)
    end
  end

  let(:scenario_id) { 101 }
  let(:user_id) { "uid-chrome-slot-test" }
  let(:result) { FakeResult.new(scenario_id: scenario_id, user_input_id: user_id) }

  def with_lambda_env
    previous_runtime = ENV["LEXICA_RPA_RUNTIME"]
    previous_queue = ENV["LEXICA_RPA_QUEUE_URL"]
    ENV["LEXICA_RPA_RUNTIME"] = "lambda"
    ENV["LEXICA_RPA_QUEUE_URL"] = "https://sqs.ap-northeast-1.amazonaws.com/860950001203/staging-lexica-rpa"
    yield
  ensure
    if previous_runtime.nil?
      ENV.delete("LEXICA_RPA_RUNTIME")
    else
      ENV["LEXICA_RPA_RUNTIME"] = previous_runtime
    end
    if previous_queue.nil?
      ENV.delete("LEXICA_RPA_QUEUE_URL")
    else
      ENV["LEXICA_RPA_QUEUE_URL"] = previous_queue
    end
  end

  def build_scenario_stub
    responses = Object.new
    responses.define_singleton_method(:where) { |*| [] }
    OpenStruct.new(
      chatbot: OpenStruct.new(user: OpenStruct.new(client: Object.new)),
      scenario_user_responses: responses
    )
  end

  def stub_offer_resolver
    resolver = Object.new
    resolver.define_singleton_method(:resolve!) { true }
    allow(Api::V2::SeleniumServices::Lexica::OfferResolver).to receive(:new).and_return(resolver)
    yield
  end

  it "timeout on attempt 0 requeues with attempt 1" do
    allow(described_class).to receive(:find_result).and_return(result)
    scheduled = nil
    allow(described_class).to receive(:perform_in) do |delay, sid, uid, attempt, *_|
      scheduled = [delay, sid, uid, attempt]
    end

    described_class.schedule_chrome_slot_retry_or_fail(
      scenario_id,
      user_id,
      "chrome_slot_timeout",
      "lexica chrome slot wait timed out",
      0
    )

    expect(scheduled[0]).to eq(described_class::CHROME_SLOT_RETRY_DELAY)
    expect(scheduled[1..]).to eq([scenario_id, user_id, 1])
    expect(result.result).to eq("running")
    expect(result.last_step_description).to eq("queued")
    expect(result.error_kind).to be_nil
  end

  it "timeout on attempt 3 marks final error without requeue" do
    allow(described_class).to receive(:find_result).and_return(result)
    called = false
    allow(described_class).to receive(:perform_in) { called = true }

    described_class.schedule_chrome_slot_retry_or_fail(
      scenario_id,
      user_id,
      "chrome_slot_timeout",
      "lexica chrome slot wait timed out",
      described_class::CHROME_SLOT_MAX_RETRIES
    )

    expect(called).to be(false)
    expect(result.result.to_s).to eq("error")
    expect(result.error_kind).to eq("chrome_slot_timeout")
    expect(result.error_message).to match(/retries exhausted/)
  end

  it "perform defers when acquire fails" do
    job = described_class.new
    scenario = build_scenario_stub
    slot = Object.new
    started_at = Time.now.to_i - 10
    scheduled = nil

    allow(Scenario).to receive(:find).and_return(scenario)
    allow(job).to receive(:find_result).and_return(result)
    stub_offer_resolver do
      allow(Api::V2::SeleniumServices::ChromeSlot).to receive(:new).and_return(slot)
      slot.define_singleton_method(:acquire) { false }
      allow(described_class).to receive(:perform_in) do |delay, sid, uid, attempt, wait_started|
        scheduled = [delay, sid, uid, attempt, wait_started]
      end
      job.perform(scenario_id, user_id, 0, started_at)
    end

    expect(scheduled[0]).to eq(described_class::SLOT_DEFER_DELAY)
    expect(scheduled[1..]).to eq([scenario_id, user_id, 0, started_at])
    expect(result.last_step_description).to eq("queued")
  end

  it "perform lambda enqueues result id only" do
    job = described_class.new
    scenario = build_scenario_stub
    enqueued = nil
    with_lambda_env do
      allow(Scenario).to receive(:find).and_return(scenario)
      allow(job).to receive(:find_result).and_return(result)
      stub_offer_resolver do
        allow(Api::V2::SeleniumServices::ChromeSlot).to receive(:new) { raise "chrome started" }
        allow(Api::V2::Lexica::RpaQueue).to receive(:enqueue) do |id, delay_seconds: 0|
          enqueued = [id, delay_seconds]
        end
        job.perform(scenario_id, user_id, 0, Time.now.to_i)
      end
    end

    expect(enqueued).to eq([55, 0])
    body = Api::V2::Lexica::RpaQueue.message_body(55)
    expect(JSON.parse(body)).to eq({ "selenium_result_id" => 55 })
    expect(body).not_to include("token")
    expect(body).not_to include("password")
    expect(body).not_to include("card_number")
  end

  it "perform wall timeout schedules chrome slot retry" do
    job = described_class.new
    scenario = build_scenario_stub
    started_at = Time.now.to_i - Api::V2::SeleniumServices::ChromeSlot::WAIT_SECONDS - 1
    called = nil

    allow(Scenario).to receive(:find).and_return(scenario)
    allow(job).to receive(:find_result).and_return(result)
    stub_offer_resolver do
      allow(described_class).to receive(:schedule_chrome_slot_retry_or_fail) do |sid, uid, kind, _msg, attempt|
        called = [sid, uid, kind, attempt]
      end
      job.perform(scenario_id, user_id, 1, started_at)
    end

    expect(called).to eq([scenario_id, user_id, "chrome_slot_timeout", 1])
  end

  it "recover_chrome_slot_orphan schedules retry" do
    scheduled = nil
    allow(described_class).to receive(:find_result).and_return(result)
    allow(described_class).to receive(:perform_in) do |delay, sid, uid, attempt, *_|
      scheduled = [delay, sid, uid, attempt]
    end

    described_class.recover_chrome_slot_orphan!(result)

    expect(scheduled[0]).to eq(described_class::CHROME_SLOT_RETRY_DELAY)
    expect(scheduled[1..]).to eq([scenario_id, user_id, 1])
  end
end
