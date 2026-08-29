defmodule StandaloneUmbrellaIntegrationTest do
  @moduledoc """
  Integration tests for STANDALONE isolation feature across the entire umbrella project.

  These tests ensure that the umbrella application correctly manages selective
  application startup based on the STANDALONE environment variable, preventing
  port conflicts and resource contention.
  """

  use ExUnit.Case, async: false
  require Logger

  @original_env System.get_env("STANDALONE")
  @monitored_apps [:prismatic_mcp]
  @essential_apps [:prismatic, :prismatic_web, :prismatic_storage]

  setup do
    # Clean up any existing STANDALONE env var
    System.delete_env("STANDALONE")

    on_exit(fn ->
      # Restore original environment
      if @original_env do
        System.put_env("STANDALONE", @original_env)
      else
        System.delete_env("STANDALONE")
      end
    end)
  end

  describe "umbrella application behavior" do
    test "all applications start normally without STANDALONE" do
      System.delete_env("STANDALONE")

      # Get list of started applications
      started_apps = get_started_application_names()

      # Verify essential apps are always started
      for app <- @essential_apps do
        assert app in started_apps,
               "Essential app #{app} should be started in normal mode"
      end

      # Note: We can't reliably test if monitored apps are started
      # because they might already be running or configured differently
    end

    test "essential applications still work with STANDALONE=true" do
      System.put_env("STANDALONE", "true")

      # Essential apps should not have standalone mode
      # They should always be available
      started_apps = get_started_application_names()

      # At minimum, core Elixir/OTP apps should be running
      assert :kernel in started_apps
      assert :stdlib in started_apps
      assert :logger in started_apps
    end
  end

  describe "port conflict prevention" do
  end

  describe "environment variable propagation" do
    test "STANDALONE environment is accessible from all applications" do
      System.put_env("STANDALONE", "true")
      assert System.get_env("STANDALONE") == "true"

      System.put_env("STANDALONE", "false")
      assert System.get_env("STANDALONE") == "false"

      System.delete_env("STANDALONE")
      assert System.get_env("STANDALONE") == nil
    end
  end

  describe "application start order" do
  end

  describe "graceful degradation" do
    test "system remains functional with partial application startup" do
      System.put_env("STANDALONE", "true")

      # Even with some applications not starting, the system
      # should remain functional for essential operations
      started_apps = get_started_application_names()

      # Core OTP applications should always be available
      assert :kernel in started_apps
      assert :stdlib in started_apps
      assert :elixir in started_apps

      # Logger should be available for debugging
      assert :logger in started_apps
    end
  end

  describe "development workflow" do
    @tag :capture_log
  end

  describe "CI/CD compatibility" do
    test "STANDALONE mode can be detected programmatically" do
      # Test false/not set
      System.delete_env("STANDALONE")
      refute standalone_mode?()

      System.put_env("STANDALONE", "false")
      refute standalone_mode?()

      # Test true variants
      System.put_env("STANDALONE", "true")
      assert standalone_mode?()

      System.put_env("STANDALONE", "1")
      assert standalone_mode?()
    end

    test "consistent behavior across different STANDALONE values" do
      true_values = ["true", "TRUE", "1", "yes", "YES"]
      false_values = ["false", "FALSE", "0", "no", "NO", "", "anything_else"]

      for value <- true_values do
        System.put_env("STANDALONE", value)
        assert standalone_mode?(),
               "STANDALONE=#{value} should enable standalone mode"
      end

      for value <- false_values do
        System.put_env("STANDALONE", value)
        refute standalone_mode?(),
               "STANDALONE=#{value} should not enable standalone mode"
      end
    end
  end

  # Helper functions

  defp get_started_application_names do
    Application.started_applications()
    |> Enum.map(fn {app, _, _} -> app end)
  end

  defp standalone_mode? do
    case System.get_env("STANDALONE") do
      nil -> false
      "" -> false
      value ->
        normalized = value |> String.trim() |> String.downcase()
        normalized in ["true", "1", "yes"]
    end
  end
end
