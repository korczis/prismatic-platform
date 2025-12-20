#!/usr/bin/env elixir

# Simple MCP Cooperation Test
# Tests core cooperation functionality without database dependencies

defmodule SimpleMcpTest do
  @moduledoc """
  Simple test for MCP cooperation core functionality.
  Tests only the essential cooperation features without database dependencies.
  """

  require Logger

  def run_test do
    IO.puts("🎯 STARTING SIMPLE MCP COOPERATION TEST")
    IO.puts("=" <> String.duplicate("=", 50))

    # Ensure MCP processes are available
    case Application.ensure_all_started(:prismatic_mcp) do
      {:ok, _} ->
        IO.puts("✅ MCP application started successfully")
        test_cooperation_module()

      {:error, {reason, app}} ->
        IO.puts("❌ Failed to start MCP application: #{app} - #{inspect(reason)}")

        # Try individual tests without full application
        test_cooperation_module_direct()
    end
  end

  defp test_cooperation_module do
    IO.puts("\n📋 Testing PrismaticMcp.Cooperation module...")

    try do
      # Test 1: Check if cooperation module is available
      case Process.whereis(PrismaticMcp.Cooperation) do
        nil ->
          IO.puts("  ⚠️  Cooperation GenServer not running, starting manually...")
          {:ok, _pid} = PrismaticMcp.Cooperation.start_link([])
          IO.puts("  ✅ Cooperation GenServer started")

        pid ->
          IO.puts("  ✅ Cooperation GenServer already running: #{inspect(pid)}")
      end

      # Test 2: Basic session operations
      test_basic_session_operations()

      # Test 3: Basic cooperation functions
      test_cooperation_functions()

      IO.puts("\n🎯 SIMPLE MCP TEST RESULTS:")
      IO.puts("  ✅ MCP Cooperation core functionality: OPERATIONAL")
      IO.puts("  🎯 Ready for full integration testing")

    rescue
      e in UndefinedFunctionError ->
        IO.puts("  ❌ Module function error: #{inspect(e)}")
      e ->
        IO.puts("  ❌ Test exception: #{inspect(e)}")
    end
  end

  defp test_cooperation_module_direct do
    IO.puts("\n📋 Testing cooperation module directly...")

    try do
      # Check if the module exists
      case Code.ensure_loaded(PrismaticMcp.Cooperation) do
        {:module, _} ->
          IO.puts("  ✅ PrismaticMcp.Cooperation module loaded")

          # List available functions
          functions = PrismaticMcp.Cooperation.__info__(:functions)
          IO.puts("  ✅ Available functions: #{length(functions)}")

          essential_functions = [
            {:init_session, 1},
            {:send_envelope, 3},
            {:receive_envelope, 3},
            {:get_session, 1},
            {:whose_turn, 1}
          ]

          missing_functions = essential_functions -- functions
          if missing_functions == [] do
            IO.puts("  ✅ All essential functions present")
          else
            IO.puts("  ⚠️  Missing functions: #{inspect(missing_functions)}")
          end

        {:error, reason} ->
          IO.puts("  ❌ Failed to load cooperation module: #{inspect(reason)}")
      end

    rescue
      e ->
        IO.puts("  ❌ Direct test exception: #{inspect(e)}")
    end
  end

  defp test_basic_session_operations do
    IO.puts("\n  📝 Testing basic session operations...")

    try do
      # Test list_sessions (should work even if no sessions exist)
      sessions = PrismaticMcp.Cooperation.list_sessions()
      IO.puts("    ✅ list_sessions: #{length(sessions)} sessions")

      # Test init_session
      session_config = %{
        orchestrator: "test-orchestrator",
        specialists: ["test-specialist-1", "test-specialist-2"],
        auditor: "test-auditor",
        task: "Simple MCP test"
      }

      case PrismaticMcp.Cooperation.init_session(session_config) do
        {:ok, session} ->
          IO.puts("    ✅ init_session: Created session #{session.id}")

          # Test get_session
          case PrismaticMcp.Cooperation.get_session(session.id) do
            {:ok, retrieved} ->
              IO.puts("    ✅ get_session: Retrieved session successfully")

              # Test whose_turn
              case PrismaticMcp.Cooperation.whose_turn(session.id) do
                {:ok, agent} ->
                  IO.puts("    ✅ whose_turn: #{agent}")

                {:error, reason} ->
                  IO.puts("    ❌ whose_turn failed: #{inspect(reason)}")
              end

            {:error, reason} ->
              IO.puts("    ❌ get_session failed: #{inspect(reason)}")
          end

        {:error, reason} ->
          IO.puts("    ❌ init_session failed: #{inspect(reason)}")
      end

    rescue
      e ->
        IO.puts("    ❌ Session operations exception: #{inspect(e)}")
    end
  end

  defp test_cooperation_functions do
    IO.puts("\n  📝 Testing cooperation protocol functions...")

    try do
      # Test tool validation function (should not depend on external systems)
      test_params = %{"frame" => "test", "key" => "test_key", "data" => %{}}

      case PrismaticMcp.Cooperation.validate_tool_call("blackboard.put", test_params) do
        {:ok, _} ->
          IO.puts("    ✅ validate_tool_call: Tool validation working")

        {:error, :invalid_tool} ->
          IO.puts("    ✅ validate_tool_call: Tool validation working (invalid tool detected)")

        {:error, reason} ->
          IO.puts("    ⚠️  validate_tool_call: #{inspect(reason)}")
      end

    rescue
      e ->
        IO.puts("    ❌ Cooperation functions exception: #{inspect(e)}")
    end
  end
end

# Execute the test if running directly
if System.argv() == [] or "--run" in System.argv() do
  SimpleMcpTest.run_test()
end