# frozen_string_literal: true

require "rails_helper"
require "ostruct"

RSpec.describe Api::V2::SeleniumServices::Lexica do
  describe ".extract_path" do
    it "defaults to first_time when guest omits path radio" do
      expect(described_class.extract_path([])).to eq("first_time")
    end

    it "defaults to first_time when only non-path rows are present" do
      rows = [OpenStruct.new(data_input_name: "payment_method", value: "gmo_atobarai")]
      expect(described_class.extract_path(rows)).to eq("first_time")
    end

    it "uses an explicit path value" do
      rows = [OpenStruct.new(data_input_name: "path", value: "existing")]
      expect(described_class.extract_path(rows)).to eq("existing")
    end

    it "raises when path row is present but unknown" do
      rows = [OpenStruct.new(data_input_name: "path", value: "mystery")]
      expect { described_class.extract_path(rows) }.to raise_error(ArgumentError, /unknown lexica path/)
    end
  end
end
