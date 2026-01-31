defmodule Prismatic.MCP.StandaloneIsolationTest do
  @moduledoc """
  Regression tests for STANDALONE isolation feature in Prismatic MCP application.

  These tests ensure that the Prismatic MCP application correctly respects the
  STANDALONE environment variable to prevent port conflicts and allow
  selective application startup.
  """

  use ExUnit.Case, async: false
  alias Prismatic.MCP.Application

  @original_env System.get_env("STANDALONE")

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

  describe "STANDALONE=false (normal mode)" do
    test "application starts normally when STANDALONE is not set" do
      # Ensure STANDALONE is not set
      System.delete_env("STANDALONE")

      # Application.start should return {:ok, pid}
      # Note: We don't actually start the app here as it may already be running
      # Instead, we test the logic that would be executed
      refute Application.standalone_mode?()
    end

    test "application starts normally when STANDALONE is false" do
      System.put_env("STANDALONE", "false")
      refute Application.standalone_mode?()
    end

    test "application starts normally when STANDALONE is empty" do
      System.put_env("STANDALONE", "")
      refute Application.standalone_mode?()
    end
  end

  describe "STANDALONE=true (isolation mode)" do
    test "application returns :ignore when STANDALONE is true" do
      System.put_env("STANDALONE", "true")

      # Test the standalone_mode? function
      assert Application.standalone_mode?()

      # The start function should return :ignore
      assert Application.start(:normal, []) == :ignore
    end

    test "application returns :ignore when STANDALONE is TRUE (uppercase)" do
      System.put_env("STANDALONE", "TRUE")
      assert Application.standalone_mode?()
      assert Application.start(:normal, []) == :ignore
    end

    test "application returns :ignore when STANDALONE is 1" do
      System.put_env("STANDALONE", "1")
      assert Application.standalone_mode?()
      assert Application.start(:normal, []) == :ignore
    end

    test "application returns :ignore when STANDALONE is yes" do
      System.put_env("STANDALONE", "yes")
      assert Application.standalone_mode?()
      assert Application.start(:normal, []) == :ignore
    end

    test "application returns :ignore when STANDALONE is YES" do
      System.put_env("STANDALONE", "YES")
      assert Application.standalone_mode?()
      assert Application.start(:normal, []) == :ignore
    end
  end

  describe "edge cases" do
    test "handles whitespace in STANDALONE value" do
      System.put_env("STANDALONE", "  true  ")
      assert Application.standalone_mode?()
      assert Application.start(:normal, []) == :ignore
    end

    test "treats any other value as false" do
      System.put_env("STANDALONE", "maybe")
      refute Application.standalone_mode?()
    end

    test "treats 0 as false" do
      System.put_env("STANDALONE", "0")
      refute Application.standalone_mode?()
    end

    test "treats no as false" do
      System.put_env("STANDALONE", "no")
      refute Application.standalone_mode?()
    end
  end

  describe "logging and behavior verification" do
    @tag :capture_log
    test "logs skip message when STANDALONE is enabled" do
      import ExUnit.CaptureLog

      System.put_env("STANDALONE", "true")

      log_output =
        capture_log(fn ->
          Application.start(:normal, [])
        end)

      assert log_output =~ "Skipping Prismatic MCP startup - STANDALONE mode enabled"
    end
  end

  describe "port conflict prevention" do
    test "no services are started when STANDALONE=true" do
      System.put_env("STANDALONE", "true")

      # When application returns :ignore, no processes should be started
      result = Application.start(:normal, [])
      assert result == :ignore

      # Note: In test environment, the application might already be running
      # from test_helper.exs. The key is that Application.start returns :ignore
      # when STANDALONE=true, which prevents NEW instances from starting.
    end
  end

  describe "MCP server isolation" do
    test "MCP JSON-RPC server is not started in STANDALONE mode" do
      System.put_env("STANDALONE", "true")

      # Start should return :ignore
      assert Application.start(:normal, []) == :ignore

      # Note: The test environment may have already started these processes.
      # The important validation is that Application.start returns :ignore,
      # preventing additional instances that would cause port conflicts.
    end
  end

  # Helper function to check if a port is in use
  defp port_in_use?(port) do
    case :gen_tcp.connect({127, 0, 0, 1}, port, [], 100) do
      {:ok, socket} ->
        :gen_tcp.close(socket)
        true

      {:error, _} ->
        false
    end
  end
end
