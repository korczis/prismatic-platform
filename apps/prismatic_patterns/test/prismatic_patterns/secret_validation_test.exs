defmodule PrismaticPatterns.SecretValidationTest do
  use ExUnit.Case, async: true

  alias PrismaticPatterns.SecretValidation

  setup do
    # Clear environment variables before each test
    System.delete_env("TEST_SECRET")
    System.delete_env("TEST_URL")
    System.delete_env("TEST_BASE64")
    System.delete_env("TEST_HEX")
    System.delete_env("TEST_EMAIL")
    :ok
  end

  describe "validate_required/1" do
    test "passes when all required vars are set" do
      System.put_env("TEST_SECRET", "secret_value")
      System.put_env("TEST_URL", "https://example.com")

      assert :ok = SecretValidation.validate_required(["TEST_SECRET", "TEST_URL"])
    end

    test "fails when required vars are missing" do
      assert {:error, errors} = SecretValidation.validate_required(["MISSING_VAR"])
      assert length(errors) == 1
      assert List.first(errors).variable == "MISSING_VAR"
      assert List.first(errors).reason == :missing
    end

    test "validates minimum length" do
      System.put_env("SHORT_SECRET", "abc")

      assert {:error, errors} = SecretValidation.validate_required([
        {"SHORT_SECRET", [min_length: 10]}
      ])

      assert length(errors) == 1
      assert List.first(errors).reason == :too_short
    end

    test "validates URL format" do
      System.put_env("INVALID_URL", "not-a-url")

      assert {:error, errors} = SecretValidation.validate_required([
        {"INVALID_URL", [format: :url]}
      ])

      assert length(errors) == 1
      assert List.first(errors).reason == :invalid_format
    end

    test "validates base64 format" do
      System.put_env("VALID_BASE64", Base.encode64("test"))
      System.put_env("INVALID_BASE64", "not-base64!")

      assert :ok = SecretValidation.validate_required([
        {"VALID_BASE64", [format: :base64]}
      ])

      assert {:error, errors} = SecretValidation.validate_required([
        {"INVALID_BASE64", [format: :base64]}
      ])

      assert length(errors) == 1
    end

    test "validates hex format" do
      System.put_env("VALID_HEX", "deadbeef")
      System.put_env("INVALID_HEX", "not-hex!")

      assert :ok = SecretValidation.validate_required([
        {"VALID_HEX", [format: :hex]}
      ])

      assert {:error, errors} = SecretValidation.validate_required([
        {"INVALID_HEX", [format: :hex]}
      ])

      assert length(errors) == 1
    end

    test "validates email format" do
      System.put_env("VALID_EMAIL", "test@example.com")
      System.put_env("INVALID_EMAIL", "not-an-email")

      assert :ok = SecretValidation.validate_required([
        {"VALID_EMAIL", [format: :email]}
      ])

      assert {:error, errors} = SecretValidation.validate_required([
        {"INVALID_EMAIL", [format: :email]}
      ])

      assert length(errors) == 1
    end

    test "validates regex format" do
      System.put_env("MATCHING_VAR", "ABC123")
      System.put_env("NON_MATCHING_VAR", "abc123")

      assert :ok = SecretValidation.validate_required([
        {"MATCHING_VAR", [format: {:regex, ~r/^[A-Z0-9]+$/}]}
      ])

      assert {:error, errors} = SecretValidation.validate_required([
        {"NON_MATCHING_VAR", [format: {:regex, ~r/^[A-Z0-9]+$/}]}
      ])

      assert length(errors) == 1
    end

    test "validates with custom function" do
      System.put_env("CUSTOM_VAR", "valid_value")

      validator_fn = fn value -> String.starts_with?(value, "valid") end

      assert :ok = SecretValidation.validate_required([
        {"CUSTOM_VAR", validator_fn}
      ])

      System.put_env("CUSTOM_VAR", "invalid_value")

      assert {:error, errors} = SecretValidation.validate_required([
        {"CUSTOM_VAR", validator_fn}
      ])

      assert length(errors) == 1
      assert List.first(errors).reason == :custom_failed
    end
  end

  describe "validate_required!/1" do
    test "raises on validation failure" do
      assert_raise RuntimeError, ~r/Required secrets validation failed/, fn ->
        SecretValidation.validate_required!(["MISSING_SECRET"])
      end
    end

    test "passes silently on success" do
      System.put_env("PRESENT_SECRET", "value")
      assert :ok = SecretValidation.validate_required!(["PRESENT_SECRET"])
    end
  end

  describe "validate_for_env/2" do
    test "validates only in specified environment" do
      System.put_env("ENV_SECRET", "value")

      # Should validate in test environment
      assert :ok = SecretValidation.validate_for_env(["ENV_SECRET"], :test)

      # Should skip in other environments
      assert :ok = SecretValidation.validate_for_env(["MISSING_SECRET"], :prod)
    end
  end

  describe "validate_production!/1" do
    test "skips validation in non-production environments" do
      # Should not raise in test environment even with missing secrets
      assert :ok = SecretValidation.validate_production!(["MISSING_PROD_SECRET"])
    end
  end

  describe "validate_urls!/1" do
    test "validates URL format for multiple variables" do
      System.put_env("URL1", "https://example.com")
      System.put_env("URL2", "http://localhost:3000")

      assert :ok = SecretValidation.validate_urls!(["URL1", "URL2"])
    end

    test "fails on invalid URLs" do
      System.put_env("INVALID_URL", "not-a-url")

      assert_raise RuntimeError, fn ->
        SecretValidation.validate_urls!(["INVALID_URL"])
      end
    end
  end

  describe "validate_conditional/1" do
    test "validates only rules with true conditions" do
      System.put_env("CONDITIONAL_SECRET", "value")

      rules = [
        {"CONDITIONAL_SECRET", fn -> true end},
        {"MISSING_SECRET", fn -> false end}  # Won't be checked
      ]

      assert :ok = SecretValidation.validate_conditional(rules)
    end

    test "fails when condition is true but secret missing" do
      rules = [
        {"MISSING_CONDITIONAL", fn -> true end}
      ]

      assert {:error, errors} = SecretValidation.validate_conditional(rules)
      assert length(errors) == 1
    end
  end
end
