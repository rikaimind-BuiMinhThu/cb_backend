# frozen_string_literal: true

require "rails_helper"

RSpec.describe Api::V2::ParamSecurity do
  describe ".encrypt / .decrypt!" do
    it "roundtrips plaintext" do
      config = described_class.validate_config!(
        mode: "encrypt",
        params: [],
        key: "secretkey123",
      )
      cipher = described_class.encrypt("plain-secret", config)
      expect(described_class.ciphertext?(cipher)).to be(true)
      expect(described_class.decrypt!(cipher, config)).to eq("plain-secret")
    end

    it "rejects bad ciphertext" do
      config = described_class.validate_config!(
        mode: "encrypt",
        params: [],
        key: "secretkey123",
      )
      expect {
        described_class.decrypt!("aes256gcm:v1:not-valid-base64!!!", config)
      }.to raise_error(Api::V2::ParamSecurity::Error)
    end
  end

  describe ".validate_config!" do
    it "stores bcrypt algorithm for hash mode" do
      config = described_class.validate_config!(
        mode: "hash",
        params: [],
        salt: "pepper",
      )
      expect(config["mode"]).to eq("hash")
      expect(config["algorithm"]).to eq("bcrypt")
      expect(described_class.hash_mode?(config)).to be(true)
      expect(described_class.encrypt_mode?(config)).to be(false)
    end

    it "requires a long enough encrypt key" do
      error = nil
      begin
        described_class.validate_config!(mode: "encrypt", params: [], key: "short")
      rescue Api::V2::ParamSecurity::Error => e
        error = e
      end
      expect(error).to be_a(Api::V2::ParamSecurity::Error)
      expect(error.code).to eq("param_security_invalid_config")
    end
  end

  describe ".covers?" do
    it "covers all fields when encrypt mode has empty params list" do
      config = described_class.validate_config!(
        mode: "encrypt",
        params: [],
        key: "secretkey123",
      )
      expect(described_class.covers?(config, "password")).to be(true)
      expect(described_class.covers?(config, "user_email")).to be(true)
      expect(described_class.covers?(config, "any_field")).to be(true)
    end

    it "does not cover fields in none mode" do
      config = described_class.normalize(mode: "none")
      expect(described_class.covers?(config, "password")).to be(false)
    end
  end

  describe ".reveal" do
    it "returns jwt payload data and skips bcrypt" do
      payload = { "data" => "my-password", "exp" => (Time.current + 1.hour).to_i }
      token = JWT.encode(payload, ScenarioUserResponse::SECRET_KEY)
      expect(described_class.reveal(token)).to eq("my-password")
      expect(described_class.reveal("$2a$12$abcdefghijklmnopqrstuv")).to be_nil
      expect(described_class.reveal("plain")).to eq("plain")
    end
  end
end
