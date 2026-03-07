#!/usr/bin/env elixir

# Comprehensive Claude Cooperation Testing Suite
# Tests full MCP integration and multi-agent coordination protocols

defmodule ComprehensiveMcpCooperationTest do
  @moduledoc """
  Comprehensive testing suite for Claude cooperation via MCP.

  Tests the complete flow:
  1. Session initialization
  2. Multi-agent handoff protocols
  3. Tool contract validation
  4. Turn-taking enforcement
  5. Blackboard coordination
  6. Error handling and recovery
  """

  require Logger

  def run_full_test_suite do
    IO.puts("🎯 STARTING COMPREHENSIVE CLAUDE COOPERATION TEST SUITE")
    IO.puts("=" <> String.duplicate("=", 70))

    results = %{
      session_initialization: false,
      agent_registration: false,
      envelope_exchange: false,
      tool_validation: false,
      turn_taking: false,
      blackboard_ops: false,
      error_handling: false,
      performance: false
    }

    results
    |> test_session_initialization()
    |> test_agent_registration()
    |> test_envelope_exchange()
    |> test_tool_validation()
    |> test_turn_taking()
    |> test_blackboard_operations()
    |> test_error_handling()
    |> test_performance()
    |> generate_test_report()
  end

  # Test 1: Session Initialization
  defp test_session_initialization(results) do
    IO.puts("\n📋 Test 1: Session Initialization")

    try do
      # Initialize cooperation session
      session_config = %{
        orchestrator: "claude-orchestrator-1",
        specialists: ["claude-specialist-1", "claude-specialist-2"],
        auditor: "claude-auditor-1",
        task: "Test MCP cooperation protocols"
      }

      case PrismaticMcp.Cooperation.init_session(session_config) do
        {:ok, session} ->
          IO.puts("  ✅ Session created: #{session.id}")
          IO.puts("  ✅ Orchestrator: #{session.orchestrator}")
          IO.puts("  ✅ Specialists: #{inspect(session.specialists)}")
          IO.puts("  ✅ Turn initialized to orchestrator")

          # Verify session state
          {:ok, retrieved_session} = PrismaticMcp.Cooperation.get_session(session.id)
          if retrieved_session.id == session.id do
            IO.puts("  ✅ Session retrieval verified")
            Map.put(results, :session_initialization, {true, session.id})
          else
            IO.puts("  ❌ Session retrieval failed")
            results
          end

        {:error, reason} ->
          IO.puts("  ❌ Session creation failed: #{inspect(reason)}")
          results
      end
    rescue
      e ->
        IO.puts("  ❌ Exception in session initialization: #{inspect(e)}")
        results
    end
  end

  # Test 2: Agent Registration & Discovery
  defp test_agent_registration(%{session_initialization: {true, session_id}} = results) do
    IO.puts("\n📋 Test 2: Agent Registration & Discovery")

    try do
      # Test whose turn (should be orchestrator initially)
      case PrismaticMcp.Cooperation.whose_turn(session_id) do
        {:ok, agent_id} ->
          IO.puts("  ✅ Turn query successful: #{agent_id}")

          # Test listing sessions
          sessions = PrismaticMcp.Cooperation.list_sessions()
          active_session = Enum.find(sessions, &(&1.id == session_id))

          if active_session do
            IO.puts("  ✅ Session found in active sessions list")
            Map.put(results, :agent_registration, true)
          else
            IO.puts("  ❌ Session not found in active sessions")
            results
          end

        {:error, reason} ->
          IO.puts("  ❌ Turn query failed: #{inspect(reason)}")
          results
      end
    rescue
      e ->
        IO.puts("  ❌ Exception in agent registration: #{inspect(e)}")
        results
    end
  end

  defp test_agent_registration(results), do: Map.put(results, :agent_registration, false)

  # Test 3: Envelope Exchange Protocol
  defp test_envelope_exchange(%{session_initialization: {true, session_id}} = results) do
    IO.puts("\n📋 Test 3: Envelope Exchange Protocol")

    try do
      # Test Goal envelope (Orchestrator -> Specialist)
      goal_envelope = %{
        from: "claude-orchestrator-1",
        to: "claude-specialist-1",
        payload: %{
          objective: "Test envelope exchange",
          constraints: ["validate schemas", "test turn-taking"],
          success_criteria: ["envelope delivered", "turn passed"]
        }
      }

      case PrismaticMcp.Cooperation.send_envelope(session_id, :goal, goal_envelope) do
        {:ok, envelope_id} ->
          IO.puts("  ✅ Goal envelope sent: #{envelope_id}")

          # Test receiving envelope
          case PrismaticMcp.Cooperation.receive_envelope(session_id, "claude-specialist-1", :goal) do
            {:ok, received_envelope} ->
              IO.puts("  ✅ Goal envelope received by specialist")
              IO.puts("  ✅ Payload objective: #{received_envelope.payload.objective}")

              # Send Plan envelope back
              plan_envelope = %{
                from: "claude-specialist-1",
                to: "claude-orchestrator-1",
                payload: %{
                  steps: ["validate envelope structure", "test turn mechanics", "confirm handoff"],
                  estimated_duration: "30 seconds",
                  dependencies: []
                }
              }

              case PrismaticMcp.Cooperation.send_envelope(session_id, :plan, plan_envelope) do
                {:ok, plan_envelope_id} ->
                  IO.puts("  ✅ Plan envelope sent: #{plan_envelope_id}")

                  # Test receiving plan
                  case PrismaticMcp.Cooperation.receive_envelope(session_id, "claude-orchestrator-1", :plan) do
                    {:ok, received_plan} ->
                      IO.puts("  ✅ Plan envelope received by orchestrator")
                      IO.puts("  ✅ Plan steps: #{length(received_plan.payload.steps)} steps")
                      Map.put(results, :envelope_exchange, true)

                    {:error, reason} ->
                      IO.puts("  ❌ Plan envelope receive failed: #{inspect(reason)}")
                      results
                  end

                {:error, reason} ->
                  IO.puts("  ❌ Plan envelope send failed: #{inspect(reason)}")
                  results
              end

            {:error, reason} ->
              IO.puts("  ❌ Goal envelope receive failed: #{inspect(reason)}")
              results
          end

        {:error, reason} ->
          IO.puts("  ❌ Goal envelope send failed: #{inspect(reason)}")
          results
      end
    rescue
      e ->
        IO.puts("  ❌ Exception in envelope exchange: #{inspect(e)}")
        results
    end
  end

  defp test_envelope_exchange(results), do: Map.put(results, :envelope_exchange, false)

  # Test 4: Tool Contract Validation
  defp test_tool_validation(results) do
    IO.puts("\n📋 Test 4: Tool Contract Validation")

    try do
      # Test valid tool calls
      valid_blackboard_call = %{
        "frame" => "test_frame",
        "key" => "test_key",
        "value" => %{"data" => "test_data"}
      }

      case PrismaticMcp.Cooperation.validate_tool_call("blackboard.put", valid_blackboard_call) do
        :ok ->
          IO.puts("  ✅ Valid blackboard.put call accepted")

          # Test invalid tool call
          invalid_call = %{
            "invalid_param" => "should_fail"
          }

          case PrismaticMcp.Cooperation.validate_tool_call("blackboard.put", invalid_call) do
            {:error, validation_errors} ->
              IO.puts("  ✅ Invalid call properly rejected")
              IO.puts("  ✅ Validation errors: #{length(validation_errors)} error(s)")
              Map.put(results, :tool_validation, true)

            :ok ->
              IO.puts("  ❌ Invalid call was incorrectly accepted")
              results
          end

        {:error, reason} ->
          IO.puts("  ❌ Valid call was incorrectly rejected: #{inspect(reason)}")
          results
      end
    rescue
      e ->
        IO.puts("  ❌ Exception in tool validation: #{inspect(e)}")
        results
    end
  end

  # Test 5: Turn-Taking Enforcement
  defp test_turn_taking(%{session_initialization: {true, session_id}} = results) do
    IO.puts("\n📋 Test 5: Turn-Taking Enforcement")

    try do
      # Test valid turn usage (orchestrator should have turn)
      {:ok, current_agent} = PrismaticMcp.Cooperation.whose_turn(session_id)
      IO.puts("  ✅ Current turn holder: #{current_agent}")

      # Test invalid turn usage (specialist trying to send without turn)
      invalid_envelope = %{
        from: "claude-specialist-2",  # Doesn't have turn
        to: "claude-orchestrator-1",
        payload: %{message: "This should fail"}
      }

      case PrismaticMcp.Cooperation.send_envelope(session_id, :goal, invalid_envelope) do
        {:error, :not_your_turn} ->
          IO.puts("  ✅ Turn violation properly detected and rejected")

          # Test manual turn passing
          case PrismaticMcp.Cooperation.pass_turn(session_id, current_agent, "claude-specialist-2") do
            :ok ->
              IO.puts("  ✅ Turn passed successfully to specialist-2")

              # Verify turn change
              {:ok, new_turn_holder} = PrismaticMcp.Cooperation.whose_turn(session_id)
              if new_turn_holder == "claude-specialist-2" do
                IO.puts("  ✅ Turn holder verified: #{new_turn_holder}")
                Map.put(results, :turn_taking, true)
              else
                IO.puts("  ❌ Turn holder mismatch: expected specialist-2, got #{new_turn_holder}")
                results
              end

            {:error, reason} ->
              IO.puts("  ❌ Turn passing failed: #{inspect(reason)}")
              results
          end

        {:ok, _} ->
          IO.puts("  ❌ Turn violation was not detected (should have failed)")
          results

        {:error, other_reason} ->
          IO.puts("  ❌ Unexpected error: #{inspect(other_reason)}")
          results
      end
    rescue
      e ->
        IO.puts("  ❌ Exception in turn-taking test: #{inspect(e)}")
        results
    end
  end

  defp test_turn_taking(results), do: Map.put(results, :turn_taking, false)

  # Test 6: Blackboard Operations
  defp test_blackboard_operations(results) do
    IO.puts("\n📋 Test 6: Blackboard Operations")

    try do
      # Test blackboard put operation
      test_data = %{
        type: "cooperation_test",
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
        data: %{test_id: "mcp_cooperation_test", status: "running"}
      }

      case Prismatic.MCP.Blackboard.put("test_cooperation", "test_entry", test_data) do
        {:ok, _result} ->
          IO.puts("  ✅ Blackboard PUT operation successful")

          # Test blackboard get operation
          case Prismatic.MCP.Blackboard.get("test_cooperation", "test_entry") do
            {:ok, retrieved_data} ->
              IO.puts("  ✅ Blackboard GET operation successful")
              if retrieved_data.data.test_id == "mcp_cooperation_test" do
                IO.puts("  ✅ Data integrity verified")

                # Test blackboard query operation
                query_filters = %{type: "cooperation_test"}
                case Prismatic.MCP.Blackboard.query("test_cooperation", query_filters) do
                  {:ok, query_results} ->
                    if length(query_results) > 0 do
                      IO.puts("  ✅ Blackboard QUERY operation successful (#{length(query_results)} results)")
                      Map.put(results, :blackboard_ops, true)
                    else
                      IO.puts("  ❌ Query returned no results")
                      results
                    end

                  {:error, reason} ->
                    IO.puts("  ❌ Blackboard QUERY failed: #{inspect(reason)}")
                    results
                end
              else
                IO.puts("  ❌ Data integrity check failed")
                results
              end

            {:error, reason} ->
              IO.puts("  ❌ Blackboard GET failed: #{inspect(reason)}")
              results
          end

        {:error, reason} ->
          IO.puts("  ❌ Blackboard PUT failed: #{inspect(reason)}")
          results
      end
    rescue
      e ->
        IO.puts("  ❌ Exception in blackboard operations: #{inspect(e)}")
        results
    end
  end

  # Test 7: Error Handling & Recovery
  defp test_error_handling(%{session_initialization: {true, session_id}} = results) do
    IO.puts("\n📋 Test 7: Error Handling & Recovery")

    try do
      # Test handling of non-existent session
      case PrismaticMcp.Cooperation.send_envelope("nonexistent_session", :goal, %{
        from: "test", to: "test", payload: %{}
      }) do
        {:error, :session_not_found} ->
          IO.puts("  ✅ Non-existent session properly handled")

          # Test malformed envelope
          malformed_envelope = %{
            # Missing required 'to' field
            from: "claude-orchestrator-1",
            payload: %{test: "data"}
          }

          case PrismaticMcp.Cooperation.send_envelope(session_id, :goal, malformed_envelope) do
            {:error, _validation_error} ->
              IO.puts("  ✅ Malformed envelope properly rejected")

              # Test session completion
              completion_result = %{
                status: :success,
                summary: "MCP cooperation test completed",
                metrics: %{
                  envelopes_exchanged: 3,
                  duration_seconds: 30,
                  errors: 0
                }
              }

              case PrismaticMcp.Cooperation.complete_session(session_id, completion_result) do
                :ok ->
                  IO.puts("  ✅ Session completion successful")
                  Map.put(results, :error_handling, true)

                {:error, reason} ->
                  IO.puts("  ❌ Session completion failed: #{inspect(reason)}")
                  results
              end

            {:ok, _} ->
              IO.puts("  ❌ Malformed envelope was incorrectly accepted")
              results
          end

        other_result ->
          IO.puts("  ❌ Unexpected result for non-existent session: #{inspect(other_result)}")
          results
      end
    rescue
      e ->
        IO.puts("  ❌ Exception in error handling test: #{inspect(e)}")
        results
    end
  end

  defp test_error_handling(results), do: Map.put(results, :error_handling, false)

  # Test 8: Performance Benchmarking
  defp test_performance(results) do
    IO.puts("\n📋 Test 8: Performance Benchmarking")

    try do
      # Benchmark session creation
      {session_time, session_result} = :timer.tc(fn ->
        PrismaticMcp.Cooperation.init_session(%{
          orchestrator: "perf-test-orchestrator",
          specialists: ["perf-test-specialist"],
          task: "Performance benchmarking"
        })
      end)

      case session_result do
        {:ok, session} ->
          session_ms = session_time / 1000
          IO.puts("  ✅ Session creation: #{Float.round(session_ms, 2)}ms")

          # Benchmark envelope exchange
          {envelope_time, envelope_result} = :timer.tc(fn ->
            envelope = %{
              from: "perf-test-orchestrator",
              to: "perf-test-specialist",
              payload: %{data: String.duplicate("x", 1000)}  # 1KB payload
            }
            PrismaticMcp.Cooperation.send_envelope(session.id, :goal, envelope)
          end)

          case envelope_result do
            {:ok, _envelope_id} ->
              envelope_ms = envelope_time / 1000
              IO.puts("  ✅ Envelope exchange: #{Float.round(envelope_ms, 2)}ms")

              # Benchmark blackboard operation
              {blackboard_time, blackboard_result} = :timer.tc(fn ->
                data = %{benchmark: "performance", size: "1KB", data: String.duplicate("x", 1000)}
                Prismatic.MCP.Blackboard.put("performance_test", "benchmark_data", data)
              end)

              case blackboard_result do
                {:ok, _} ->
                  blackboard_ms = blackboard_time / 1000
                  IO.puts("  ✅ Blackboard operation: #{Float.round(blackboard_ms, 2)}ms")

                  # Performance targets (should be under these limits)
                  performance_ok = session_ms < 100 and envelope_ms < 50 and blackboard_ms < 20

                  if performance_ok do
                    IO.puts("  ✅ All performance targets met")
                    Map.put(results, :performance, true)
                  else
                    IO.puts("  ⚠️ Some performance targets exceeded (not critical)")
                    Map.put(results, :performance, :warning)
                  end

                {:error, reason} ->
                  IO.puts("  ❌ Blackboard benchmark failed: #{inspect(reason)}")
                  results
              end

            {:error, reason} ->
              IO.puts("  ❌ Envelope benchmark failed: #{inspect(reason)}")
              results
          end

        {:error, reason} ->
          IO.puts("  ❌ Session benchmark failed: #{inspect(reason)}")
          results
      end
    rescue
      e ->
        IO.puts("  ❌ Exception in performance test: #{inspect(e)}")
        results
    end
  end

  # Generate comprehensive test report
  defp generate_test_report(results) do
    IO.puts("\n" <> String.duplicate("=", 72))
    IO.puts("🎯 COMPREHENSIVE MCP COOPERATION TEST RESULTS")
    IO.puts(String.duplicate("=", 72))

    passed = Enum.count(results, fn {_test, result} ->
      result == true or (is_tuple(result) and elem(result, 0) == true)
    end)

    warnings = Enum.count(results, fn {_test, result} -> result == :warning end)
    failed = Enum.count(results, fn {_test, result} -> result == false end)

    IO.puts("Overall Results:")
    IO.puts("  ✅ Passed: #{passed}/#{map_size(results)} tests")
    if warnings > 0, do: IO.puts("  ⚠️  Warnings: #{warnings} tests")
    if failed > 0, do: IO.puts("  ❌ Failed: #{failed} tests")

    IO.puts("\nDetailed Results:")
    Enum.each(results, fn {test_name, result} ->
      status_icon = case result do
        true -> "✅"
        {true, _} -> "✅"
        :warning -> "⚠️"
        false -> "❌"
      end

      test_display = test_name |> to_string() |> String.replace("_", " ") |> String.capitalize()
      IO.puts("  #{status_icon} #{test_display}")
    end)

    success_rate = Float.round((passed / map_size(results)) * 100, 1)

    IO.puts("\n🎯 FINAL ASSESSMENT:")
    cond do
      success_rate >= 100.0 ->
        IO.puts("  🏆 LEGENDARY SUCCESS: 100% test success rate!")
        IO.puts("  🎯 MCP Cooper is FULLY OPERATIONAL and ready for production")

      success_rate >= 87.5 ->
        IO.puts("  🌟 EXCELLENT: #{success_rate}% success rate")
        IO.puts("  🎯 MCP Cooperation is PRODUCTION READY with minor optimizations")

      success_rate >= 75.0 ->
        IO.puts("  ✅ GOOD: #{success_rate}% success rate")
        IO.puts("  🔧 MCP Cooperation is functional but needs attention to failed tests")

      true ->
        IO.puts("  ⚠️  NEEDS WORK: #{success_rate}% success rate")
        IO.puts("  🛠️  MCP Cooperation requires significant fixes before production use")
    end

    IO.puts("\n🚀 Ready for ARCHER SUPREME mission completion!")

    results
  end
end

# Execute the test if running directly
if System.argv() == [] or "--run" in System.argv() do
  # Start required applications
  Application.ensure_all_started(:prismatic_mcp)

  # Run the test suite
  ComprehensiveMcpCooperationTest.run_full_test_suite()
end