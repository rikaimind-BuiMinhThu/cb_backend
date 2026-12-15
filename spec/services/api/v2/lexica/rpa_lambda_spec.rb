# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V2 Lexica RPA / Lambda helpers" do
  describe Api::V2::SeleniumServices::Lexica::Base do
    it "uses 720p and blocks images" do
      expect(described_class::WINDOW_SIZE).to eq("1280,720")
      blocked = described_class::BLOCKED_URLS
      expect(blocked).to include("*google-analytics*")
      expect(blocked.any? { |pattern| pattern.include?("png") }).to be(true)
      expect(blocked.any? { |pattern| pattern.include?("jpg") }).to be(true)
    end
  end

  describe Api::V2::Lexica::RpaClaim do
    class FakeClaimResult
      attr_reader :attrs

      def initialize(overrides = {})
        @attrs = {
          result: "running",
          order_submitted_at: nil,
          rpa_attempt: 0,
          claimed_at: nil,
          end_time: nil,
          defer_started_at: nil,
          last_step_description: "queued",
          error_kind: nil,
          client_id: 7,
          id: 9
        }.merge(overrides)
      end

      def update!(hash)
        @attrs.merge!(hash.transform_keys(&:to_sym))
      end

      def done?
        @attrs[:result].to_s == "done"
      end

      def error?
        @attrs[:result].to_s == "error"
      end

      def running?
        @attrs[:result].to_s == "running"
      end

      def retryable?
        return false if order_submitted_at.present?

        error?
      end

      def order_submitted_at
        @attrs[:order_submitted_at]
      end

      def rpa_attempt
        @attrs[:rpa_attempt]
      end

      def claimed_at
        @attrs[:claimed_at]
      end

      def end_time
        @attrs[:end_time]
      end

      def defer_started_at
        @attrs[:defer_started_at]
      end

      def id
        @attrs[:id]
      end

      def client_id
        @attrs[:client_id]
      end
    end

    it "skips when done and does not build a job" do
      result = FakeClaimResult.new(result: "done")
      allow(Api::V2::Lexica::JobPayload).to receive(:build) { raise "payload built" }
      decision = described_class.call(result, client_cap: nil, in_flight_count: 0)
      expect(decision[:action]).to eq("skip")
      expect(decision[:reason]).to eq("done")
    end

    it "skips when order already submitted" do
      result = FakeClaimResult.new(order_submitted_at: Time.current, rpa_attempt: 1)
      allow(Api::V2::Lexica::JobPayload).to receive(:build) { raise "payload built" }
      decision = described_class.call(result, client_cap: nil, in_flight_count: 0)
      expect(decision[:action]).to eq("skip")
      expect(decision[:reason]).to eq("submitted")
      expect(result.rpa_attempt).to eq(1)
    end

    it "defers without incrementing attempt" do
      result = FakeClaimResult.new(rpa_attempt: 1)
      decision = described_class.call(result, client_cap: 1, in_flight_count: 1)
      expect(decision[:action]).to eq("defer")
      expect(decision[:retry_after]).to eq(30)
      expect(result.rpa_attempt).to eq(1)
      expect(result.defer_started_at).to be_present
    end

    it "skips second claim while in flight" do
      result = FakeClaimResult.new(claimed_at: Time.current, rpa_attempt: 1)
      allow(Api::V2::Lexica::JobPayload).to receive(:build) { raise "payload built" }
      decision = described_class.call(result, client_cap: nil, in_flight_count: 0, now: Time.current)
      expect(decision[:action]).to eq("skip")
      expect(decision[:reason]).to eq("in_flight")
      expect(result.rpa_attempt).to eq(1)
    end

    it "run increments attempt once" do
      result = FakeClaimResult.new
      payload = { "result_id" => 9 }
      allow(Api::V2::Lexica::JobPayload).to receive(:build).and_return(payload)
      decision = described_class.call(result, client_cap: nil, in_flight_count: 0)
      expect(decision[:action]).to eq("run")
      expect(decision[:job]).to eq(payload)
      expect(result.rpa_attempt).to eq(1)
      expect(result.attrs[:result].to_s).to eq("running")
    end
  end

  describe Api::V2::Lexica::RpaDispatch do
    it "maps defer/run/skip actions" do
      expect(described_class.action_for("action" => "defer")).to eq(:requeue)
      expect(described_class.action_for("action" => "run")).to eq(:run)
      expect(described_class.action_for("action" => "skip")).to eq(:finish)
    end
  end

  describe Api::V2::Lexica::JobPayload do
    it "keeps token and drops pan from card payload" do
      raw = JSON.generate(
        "token_key" => "tok-1",
        "card_number" => "4111111111111111",
        "cvc" => "123"
      )
      cleaned = JSON.parse(described_class.card_for_lambda(raw))
      expect(cleaned["token_key"]).to eq("tok-1")
      expect(cleaned).not_to have_key("card_number")
      expect(cleaned).not_to have_key("cvc")
    end

    it "keeps password encrypted in claim conversation" do
      plaintext = "shop-secret-pass"
      token = JWT.encode(
        { "data" => plaintext, "exp" => (Time.current + 1.hour).to_i },
        Rails.application.secrets.secret_refresh_token
      )
      row = Struct.new(:id, :data_input_name, :value, :user_input_id).new(9, "password", token, "u-1")
      hash = described_class.new(nil).send(:conversation_hash, row)
      expect(hash["value"]).to eq(token)
      expect(hash["value"]).not_to eq(plaintext)
      expect(hash["value"].to_s).not_to include(plaintext)
    end
  end

  def stub_order_create_with(created)
    relation = Object.new
    relation.define_singleton_method(:find_or_create_by!) do |attrs|
      created << attrs.merge(bot_type: :web)
      created.last
    end
    allow(Order).to receive(:create_with).and_return(relation)
    yield
  end

  class FakeSinkRecord
    attr_reader :attrs

    def initialize
      @attrs = {
        id: 1,
        client_id: 4,
        scenario_id: 8,
        user_input_id: "visitor",
        result: "running",
        order_submitted_at: nil,
        rpa_steps: [],
        last_step_no: 0,
        lexica_order_id: nil,
        error_kind: nil,
        error_message: nil
      }
    end

    def id
      @attrs[:id]
    end

    def client_id
      @attrs[:client_id]
    end

    def scenario_id
      @attrs[:scenario_id]
    end

    def user_input_id
      @attrs[:user_input_id]
    end

    def done?
      @attrs[:result].to_s == "done"
    end

    def order_submitted_at
      @attrs[:order_submitted_at]
    end

    def lexica_order_id
      @attrs[:lexica_order_id]
    end

    def last_step_no
      @attrs[:last_step_no]
    end

    def rpa_steps_array
      Array(@attrs[:rpa_steps])
    end

    def reload
      self
    end

    def update!(hash)
      @attrs.merge!(hash.transform_keys(&:to_sym))
    end
  end

  describe Api::V2::SeleniumServices::Lexica::ActiveRecordResultSink do
    it "mark_done creates one order" do
      record = FakeSinkRecord.new
      sink = described_class.new(record)
      created = []
      stub_order_create_with(created) do
        sink.mark_done!(lexica_order_id: "L-1", last_step_no: 4, last_step_description: "完了を確認")
        sink.mark_done!(lexica_order_id: "L-1", last_step_no: 4, last_step_description: "完了を確認")
      end

      expect(created.length).to eq(1)
      expect(created[0][:client_id]).to eq(4)
      expect(created[0][:scenario_id]).to eq(8)
      expect(created[0][:user_input_id]).to eq("visitor")
      expect(created[0][:bot_type]).to eq(:web)
      expect(record.attrs[:result].to_s).to eq("done")
      expect(record.attrs[:lexica_order_id]).to eq("L-1")
    end

    it "mark_submitted sets timestamp once" do
      record = FakeSinkRecord.new
      sink = described_class.new(record)
      sink.mark_submitted!
      first = record.order_submitted_at
      sink.mark_submitted!
      expect(record.order_submitted_at).to eq(first)
    end

    it "mark_failed promotes complete url to done" do
      record = FakeSinkRecord.new
      record.attrs[:rpa_steps] = [
        { "name" => "submit_order", "url" => "https://cart.mirai-japan.co.jp/order/complete/00900685", "ok" => false }
      ]
      sink = described_class.new(record)
      created = []
      stub_order_create_with(created) do
        sink.mark_failed!(
          kind: "rpa_error",
          message: "Net::ReadTimeout",
          last_step_no: 9,
          last_step_description: "注文確定",
          screenshot_path: nil
        )
      end

      expect(created.length).to eq(1)
      expect(record.attrs[:result].to_s).to eq("done")
      expect(record.attrs[:lexica_order_id]).to eq("00900685")
      expect(record.attrs[:error_kind]).to be_nil
    end
  end

  describe Api::V2::SeleniumServices::Lexica::CompleteOrderSalvage do
    it "extracts code from url and steps" do
      url = "https://cart.mirai-japan.co.jp/order/complete/00900685"
      expect(described_class.code_from_url(url)).to eq("00900685")
      expect(
        described_class.code_from_steps(
          [{ "url" => "https://cart.mirai-japan.co.jp/order/signin" }, { "url" => url }]
        )
      ).to eq("00900685")
    end

    it "promotes via sink" do
      record = FakeSinkRecord.new
      record.attrs[:id] = 909
      record.attrs[:result] = "error"
      record.attrs[:error_kind] = "rpa_error"
      record.attrs[:rpa_steps] = [
        { "url" => "https://cart.mirai-japan.co.jp/order/complete/abc-99" }
      ]
      record.define_singleton_method(:reload) { self }
      record.define_singleton_method(:rpa_steps_array) { @attrs[:rpa_steps] }
      record.define_singleton_method(:lexica_order_id) { @attrs[:lexica_order_id] }
      record.define_singleton_method(:last_step_no) { @attrs[:last_step_no] }

      created = []
      stub_order_create_with(created) do
        expect(
          described_class.promote_record!(
            record,
            lexica_order_id: "abc-99",
            last_step_no: 3
          )
        ).to be_truthy
      end
      expect(record.attrs[:result].to_s).to eq("done")
      expect(record.attrs[:lexica_order_id]).to eq("abc-99")
      expect(created.length).to eq(1)
    end
  end

  describe "rpa-lambda handler require order" do
    it "requires checkout modules before checkout" do
      handler = File.read(Rails.root.join("rpa-lambda/handler.rb"))
      checkout_at = handler.index('lexica/checkout"')
      expect(checkout_at).to be_present

      %w[
        step_logging
        complete_order_salvage
        dom_actions
        cart_flow
        payment_delivery
        recaptcha
        complete_order
      ].each do |name|
        at = handler.index("lexica/#{name}\"")
        expect(at).to be_present, "handler must require #{name}"
        expect(at).to be < checkout_at, "#{name} must load before checkout"
      end
    end
  end

  describe Api::V2::Lexica::RpaEvents do
    class FakeEventsResult
      attr_reader :attrs

      def initialize(steps)
        @attrs = { rpa_steps: steps }
      end

      def rpa_steps_array
        Array(@attrs[:rpa_steps])
      end

      def update!(hash)
        @attrs.merge!(hash.transform_keys(&:to_sym))
        if hash.key?(:rpa_steps) || hash.key?("rpa_steps")
          raw = hash[:rpa_steps] || hash["rpa_steps"]
          @attrs[:rpa_steps] = JSON.parse(raw)
        end
      end
    end

    it "patch_last_step sets screenshot on last step" do
      result = FakeEventsResult.new([{ "name" => "detect_result", "url" => "https://cart.example/order/complete/1" }])
      response = described_class.apply(
        result,
        event: "patch_last_step",
        screenshot_path: "rpa-screenshots/1/2/3_step9.png",
        step_no: 9
      )
      expect(response[:ok]).to be(true)
      expect(result.attrs[:rpa_steps].last["screenshot_path"]).to eq("rpa-screenshots/1/2/3_step9.png")
      expect(result.attrs[:rpa_steps].last["step_no"]).to eq(9)
    end
  end
end
