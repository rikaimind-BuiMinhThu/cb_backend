require "rails_helper"

RSpec.describe Api::V2::Result do
  describe ".ok" do
    it "uses :ok status and body without code" do
      result = described_class.ok(data: { id: 1 })

      expect(result.status).to eq(:ok)
      expect(result.body).to eq(data: { id: 1 })
      expect(result.body).not_to have_key(:code)
      expect(result).to be_success
    end
  end

  describe ".created" do
    it "uses :created status" do
      result = described_class.created(data: { id: 2 })

      expect(result.status).to eq(:created)
      expect(result.body[:data][:id]).to eq(2)
    end
  end

  describe ".forbidden" do
    it "uses :forbidden and message body" do
      result = described_class.forbidden(message: "No permission")

      expect(result.status).to eq(:forbidden)
      expect(result.body).to eq(message: "No permission")
      expect(result).not_to be_success
    end
  end

  describe ".unprocessable" do
    it "uses :unprocessable_entity with message and errors" do
      result = described_class.unprocessable(message: "Fail", errors: ["x"])

      expect(result.status).to eq(:unprocessable_entity)
      expect(result.body[:message]).to eq("Fail")
      expect(result.body[:errors]).to eq(["x"])
    end
  end

  describe ".no_content" do
    it "has nil body" do
      result = described_class.no_content

      expect(result.status).to eq(:no_content)
      expect(result.body).to be_nil
    end
  end
end
