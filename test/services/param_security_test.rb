# frozen_string_literal: true

require "test_helper"

class ParamSecurityTest < ActiveSupport::TestCase
  # Pure service unit tests — do not inherit fixtures :all (broken empty selenium fixture).
  self.fixture_table_names = []

  test "encrypt roundtrip" do
    config = Api::V2::ParamSecurity.validate_config!(
      mode: "encrypt",
      params: [],
      key: "secretkey123",
    )
    cipher = Api::V2::ParamSecurity.encrypt("plain-secret", config)
    assert Api::V2::ParamSecurity.ciphertext?(cipher)
    assert_equal "plain-secret", Api::V2::ParamSecurity.decrypt!(cipher, config)
  end

  test "hash config stores bcrypt algorithm and does not decode" do
    config = Api::V2::ParamSecurity.validate_config!(
      mode: "hash",
      params: [],
      salt: "pepper",
    )
    assert_equal "hash", config["mode"]
    assert_equal "bcrypt", config["algorithm"]
    assert Api::V2::ParamSecurity.hash_mode?(config)
    refute Api::V2::ParamSecurity.encrypt_mode?(config)
  end

  test "bad ciphertext rejected" do
    config = Api::V2::ParamSecurity.validate_config!(
      mode: "encrypt",
      params: [],
      key: "secretkey123",
    )
    assert_raises(Api::V2::ParamSecurity::Error) do
      Api::V2::ParamSecurity.decrypt!("aes256gcm:v1:not-valid-base64!!!", config)
    end
  end

  test "encrypt requires key" do
    error = assert_raises(Api::V2::ParamSecurity::Error) do
      Api::V2::ParamSecurity.validate_config!(mode: "encrypt", params: [], key: "short")
    end
    assert_equal "param_security_invalid_config", error.code
  end

  test "enabled mode covers all fields without params list" do
    config = Api::V2::ParamSecurity.validate_config!(
      mode: "encrypt",
      params: [],
      key: "secretkey123",
    )
    assert Api::V2::ParamSecurity.covers?(config, "password")
    assert Api::V2::ParamSecurity.covers?(config, "user_email")
    assert Api::V2::ParamSecurity.covers?(config, "any_field")
  end

  test "reveal returns jwt payload data and skips bcrypt" do
    payload = { "data" => "my-password", "exp" => (Time.current + 1.hour).to_i }
    token = JWT.encode(payload, ScenarioUserResponse::SECRET_KEY)
    assert_equal "my-password", Api::V2::ParamSecurity.reveal(token)

    assert_nil Api::V2::ParamSecurity.reveal("$2a$12$abcdefghijklmnopqrstuv")
    assert_equal "plain", Api::V2::ParamSecurity.reveal("plain")
  end

  test "none mode does not cover fields" do
    config = Api::V2::ParamSecurity.normalize(mode: "none")
    refute Api::V2::ParamSecurity.covers?(config, "password")
  end
end
