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
      expect(result).to be_success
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
      expect(result).not_to be_success
    end
  end

  describe ".no_content" do
    it "has nil body" do
      result = described_class.no_content

      expect(result.status).to eq(:no_content)
      expect(result.body).to be_nil
      expect(result).to be_success
    end
  end

  describe ".not_found" do
    it "uses :not_found with message" do
      result = described_class.not_found(message: "Missing")

      expect(result.status).to eq(:not_found)
      expect(result.body).to eq(message: "Missing")
      expect(result.body).not_to have_key(:code)
      expect(result).not_to be_success
    end
  end

  describe ".bad_request" do
    it "uses :bad_request with message" do
      result = described_class.bad_request(message: "Bad")

      expect(result.status).to eq(:bad_request)
      expect(result.body).to eq(message: "Bad")
      expect(result).not_to be_success
    end
  end

  describe ".unauthorized" do
    it "uses :unauthorized with message" do
      result = described_class.unauthorized(message: "Auth required")

      expect(result.status).to eq(:unauthorized)
      expect(result.body).to eq(message: "Auth required")
      expect(result).not_to be_success
    end
  end

  describe ".internal_error" do
    it "uses :internal_server_error with message" do
      result = described_class.internal_error(message: "Boom")

      expect(result.status).to eq(:internal_server_error)
      expect(result.body).to eq(message: "Boom")
      expect(result).not_to be_success
    end
  end
end
