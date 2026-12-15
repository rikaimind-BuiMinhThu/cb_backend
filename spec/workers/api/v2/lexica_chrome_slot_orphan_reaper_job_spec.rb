# frozen_string_literal: true

require "rails_helper"

RSpec.describe Api::V2::LexicaChromeSlotOrphanReaperJob do
  def with_lambda_env
    previous_runtime = ENV["LEXICA_RPA_RUNTIME"]
    previous_queue = ENV["LEXICA_RPA_QUEUE_URL"]
    ENV["LEXICA_RPA_RUNTIME"] = "lambda"
    ENV["LEXICA_RPA_QUEUE_URL"] = "https://sqs.example/staging-lexica-rpa"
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

  it "skips when lambda runtime" do
    with_lambda_env do
      allow(ScenarioUserResponseSeleniumResult).to receive(:stale_queued) { raise "reaper queried rows" }
      described_class.new.perform
    end
  end

  it "recovers stale queued rows" do
    stale = Object.new
    stale.define_singleton_method(:id) { 99 }
    stale.define_singleton_method(:scenario_id) { 1 }
    stale.define_singleton_method(:user_input_id) { "u1" }

    relation = Object.new
    relation.define_singleton_method(:where) { |*| relation }
    relation.define_singleton_method(:find_each) { |&blk| blk.call(stale) }

    recovered = nil
    allow(ScenarioUserResponseSeleniumResult).to receive(:stale_queued).and_return(relation)
    allow(Api::V2::LexicaScenarioJob).to receive(:recover_chrome_slot_orphan!) { |row| recovered = row }

    described_class.new.perform

    expect(recovered).to eq(stale)
  end
end
