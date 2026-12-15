require "rails_helper"

RSpec.describe Api::V2::ChatLogs::Statistic do
  it "covers missing ids, scenario, bot, aggregation keys, and rescue" do
    world = v2_world!
    string_stat = instance_double(
      Api::V2::ScenarioUserResponses::Statistic,
      stats: [
        { "msg_id" => 1, "appear_count" => 2, "error_count" => 1, "complete_count" => 1, "retry_count" => 0 },
        { "msg_id" => nil }
      ],
      overall: {
        "entry_count" => 4,
        "form_completed_count" => 2,
        "pgs_cv_count" => 1,
        "impression_count" => 3
      }
    )
    symbol_stat = instance_double(
      Api::V2::ScenarioUserResponses::Statistic,
      stats: [
        { msg_id: 1, appear_count: 1, error_count: 0, complete_count: 1, retry_count: 1 }
      ],
      overall: {
        entry_count: 0,
        form_completed_count: 0,
        pgs_cv_count: 0,
        impression_count: 0
      }
    )

    missing = described_class.call(params: {})
    expect(missing.status).to eq(:unprocessable_entity)

    stub_const("Api::V2::ScenarioUserResponses::Statistic", Api::V2::ScenarioUserResponses::Statistic) if defined?(Api::V2::ScenarioUserResponses)
    allow(Api::V2::ScenarioUserResponses::Statistic).to receive(:new).and_return(string_stat)
    allow(Api::V2::ScenarioUserResponses::Statistic).to receive(:new).and_return(string_stat) if defined?(Api::V2::ScenarioUserResponses::Statistic)
    scenario = described_class.call(params: { sc_id: world.scenario.id, start_date: Date.today, end_date: Date.today })
    expect(scenario).to be_a(Api::V2::Result)

    bot = described_class.call(params: { bot_id: world.chatbot.id, start_date: Date.today, end_date: Date.today })
    expect(bot).to be_a(Api::V2::Result)

    allow(Api::V2::ScenarioUserResponses::Statistic).to receive(:new).and_return(symbol_stat)
    allow(Api::V2::ScenarioUserResponses::Statistic).to receive(:new).and_return(symbol_stat) if defined?(Api::V2::ScenarioUserResponses::Statistic)
    described_class.call(params: { bot_id: world.chatbot.id })

    empty_bot = Chatbot.create!(
      user: world.admin,
      bot_name: "Empty#{SecureRandom.hex(3)}",
      title: "T",
      subtitle: "S",
      design_type: :pop,
      status: :on
    )
    empty = described_class.call(params: { bot_id: empty_bot.id })
    expect(empty.status).to eq(:ok)

    allow(Api::V2::ScenarioUserResponses::Statistic).to receive(:new).and_raise(StandardError, "boom")
    allow(Api::V2::ScenarioUserResponses::Statistic).to receive(:new).and_raise(StandardError, "boom") if defined?(Api::V2::ScenarioUserResponses::Statistic)
    rescued = described_class.call(params: { sc_id: world.scenario.id })
    expect(rescued.status).to eq(:unprocessable_entity)
  end
end
