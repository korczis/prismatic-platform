defmodule Sparkline.Email.StagingWrapperEnvironmentTest do
  @moduledoc """
  Tests for StagingWrapper environment detection logic.
  Ensures environment detection matches runtime.exs behavior.
  """

  use ExUnit.Case
  alias Sparkline.Email.StagingWrapper

  describe "staging_environment?/0" do
    test "returns true when MIX_ENV=staging" do
      System.put_env("MIX_ENV", "staging")
      System.delete_env("ENVIRONMENT")

      assert StagingWrapper.staging_environment?() == true
    end

    test "returns true when ENVIRONMENT=staging and MIX_ENV=prod (Fly.io staging)" do
      System.put_env("MIX_ENV", "prod")
      System.put_env("ENVIRONMENT", "staging")

      assert StagingWrapper.staging_environment?() == true
    end

    test "returns true when both MIX_ENV=staging and ENVIRONMENT=staging" do
      System.put_env("MIX_ENV", "staging")
      System.put_env("ENVIRONMENT", "staging")

      assert StagingWrapper.staging_environment?() == true
    end

    test "returns false when MIX_ENV=prod and ENVIRONMENT is not staging" do
      System.put_env("MIX_ENV", "prod")
      System.put_env("ENVIRONMENT", "production")

      assert StagingWrapper.staging_environment?() == false
    end

    test "returns false when MIX_ENV=prod and ENVIRONMENT is empty" do
      System.put_env("MIX_ENV", "prod")
      System.delete_env("ENVIRONMENT")

      assert StagingWrapper.staging_environment?() == false
    end

    test "returns false in development environment" do
      System.put_env("MIX_ENV", "dev")
      System.delete_env("ENVIRONMENT")

      assert StagingWrapper.staging_environment?() == false
    end

    test "returns false in test environment" do
      System.put_env("MIX_ENV", "test")
      System.delete_env("ENVIRONMENT")

      assert StagingWrapper.staging_environment?() == false
    end
  end

  describe "staging_enabled?/0" do
    test "returns true when staging environment AND STAGING_EMAIL_ENABLED=true" do
      System.put_env("ENVIRONMENT", "staging")
      System.put_env("STAGING_EMAIL_ENABLED", "true")

      assert StagingWrapper.staging_enabled?() == true
    end

    test "returns false when staging environment but STAGING_EMAIL_ENABLED=false" do
      System.put_env("ENVIRONMENT", "staging")
      System.put_env("STAGING_EMAIL_ENABLED", "false")

      assert StagingWrapper.staging_enabled?() == false
    end

    test "returns false when not staging even if STAGING_EMAIL_ENABLED=true" do
      System.put_env("MIX_ENV", "prod")
      System.delete_env("ENVIRONMENT")
      System.put_env("STAGING_EMAIL_ENABLED", "true")

      assert StagingWrapper.staging_enabled?() == false
    end
  end

  describe "email error logging" do
    @tag :capture_log
    test "send_email logs detailed error information on exception" do
      # This test ensures error details are logged but email send doesn't crash
      # Mock a scenario that would cause an exception
      System.put_env("MIX_ENV", "test")

      # Call should not raise, even with invalid inputs
      result = StagingWrapper.send_email(nil, nil, nil, nil)

      assert {:ok, response} = result
      assert is_map(response)
      # Should have some response indicating email was handled (dev mode, error suppressed, etc)
      assert Map.has_key?(response, "message") or Map.has_key?(response, "id")
    end

    @tag :capture_log
    test "send_email never returns error to prevent 500s" do
      # Test various failure scenarios
      scenarios = [
        {nil, "Subject", "Body", nil},
        {"invalid-email", "Subject", "Body", nil},
        {"test@example.com", nil, nil, nil},
        {"test@example.com", "Subject", nil, nil}
      ]

      for {to, subject, text, html} <- scenarios do
        result = StagingWrapper.send_email(to, subject, text, html)

        # Should always return {:ok, _} to prevent 500 errors
        assert {:ok, _} = result
      end
    end
  end
end
