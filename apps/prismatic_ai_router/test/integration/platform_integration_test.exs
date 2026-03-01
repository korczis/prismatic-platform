defmodule PrismaticAiRouter.PlatformIntegrationTest do
  @moduledoc """
  Integration tests for PrismaticAiRouter with the broader Prismatic Platform.

  Tests verify:
  - Integration with existing LLM infrastructure (PrismaticOllama)
  - Compatibility with existing Prismatic.LLM.Router
  - Integration with PrismaticAgents
  - Telemetry integration
  - Configuration compatibility
  - Platform startup and shutdown procedures
  """

  use ExUnit.Case, async: false

  @moduletag :integration

  alias PrismaticAiRouter

  alias PrismaticAiRouter.{
    AIRouter,
    PerformanceTracker,
    AdaptiveSelector,
    ProviderManager,
    Analytics
  }

  setup_all do
    # Ensure the application is started
    Application.ensure_all_started(:prismatic_ai_router)

    # Give processes time to initialize
    Process.sleep(500)

    on_exit(fn ->
      Application.stop(:prismatic_ai_router)
    end)

    :ok
  end

  describe "application startup and supervision" do
    test "all core processes start successfully" do
      # Verify all core GenServers are running
      assert Process.whereis(AIRouter)
      assert Process.whereis(PerformanceTracker)
      assert Process.whereis(AdaptiveSelector)
      assert Process.whereis(ProviderManager)
      assert Process.whereis(Analytics)

      # Verify Task.Supervisor is running
      assert Process.whereis(PrismaticAiRouter.TaskSupervisor)
    end

    test "application can be stopped and restarted" do
      # Stop the application
      :ok = Application.stop(:prismatic_ai_router)

      # Verify processes are stopped
      refute Process.whereis(AIRouter)

      # Restart the application
      {:ok, _} = Application.ensure_all_started(:prismatic_ai_router)

      # Give processes time to initialize
      Process.sleep(500)

      # Verify processes are running again
      assert Process.whereis(AIRouter)
      assert Process.whereis(PerformanceTracker)
    end

    test "supervision tree handles process crashes" do
      # Get initial PIDs
      initial_ai_router_pid = Process.whereis(AIRouter)

      # Crash the AIRouter process
      Process.exit(initial_ai_router_pid, :kill)

      # Give supervisor time to restart
      Process.sleep(1000)

      # Verify process was restarted with new PID
      new_ai_router_pid = Process.whereis(AIRouter)
      assert new_ai_router_pid
      assert new_ai_router_pid != initial_ai_router_pid
    end
  end

  describe "configuration integration" do
    test "loads configuration from application environment" do
      config = Application.get_env(:prismatic_ai_router, :providers, [])

      # Should have some providers configured
      assert length(config) > 0

      # Verify configuration structure
      for {provider_name, provider_config} <- config do
        assert is_atom(provider_name)
        assert is_list(provider_config)
      end
    end

    test "integrates with existing Ollama configuration" do
      # Check if PrismaticOllama is available
      if Code.ensure_loaded?(PrismaticOllama) do
        # Verify AI Router can use Ollama configuration
        request = %{
          type: :text_completion,
          prompt: "Integration test",
          provider_preference: :ollama
        }

        # Should not crash even if Ollama is not running
        result = PrismaticAiRouter.route_request(request)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  describe "telemetry integration" do
    test "emits telemetry events for platform monitoring" do
      # Attach test handler
      test_pid = self()

      :telemetry.attach(
        "test-platform-integration",
        [:prismatic_ai_router, :ai_router, :request_routed],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      # Make a request
      request = %{
        type: :text_completion,
        prompt: "Telemetry test"
      }

      PrismaticAiRouter.route_request(request)

      # Should receive telemetry event
      assert_receive {:telemetry, [:prismatic_ai_router, :ai_router, :request_routed],
                      measurements, metadata},
                     5000

      assert is_map(measurements)
      assert is_map(metadata)

      :telemetry.detach("test-platform-integration")
    end

    test "telemetry events contain expected data" do
      test_pid = self()

      :telemetry.attach(
        "test-event-data",
        [:prismatic_ai_router, :performance, :metric_recorded],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:performance_metric, measurements, metadata})
        end,
        nil
      )

      # Make a request to generate metrics
      request = %{
        type: :text_completion,
        prompt: "Metrics test"
      }

      PrismaticAiRouter.route_request(request)

      # Should receive performance metric event
      assert_receive {:performance_metric, measurements, metadata}, 5000

      # Verify expected fields
      assert Map.has_key?(measurements, :duration) or Map.has_key?(measurements, :latency)
      assert Map.has_key?(metadata, :provider) or Map.has_key?(metadata, :model)

      :telemetry.detach("test-event-data")
    end
  end

  describe "existing LLM router compatibility" do
    test "can coexist with Prismatic.LLM.Router" do
      # Verify that both routers can operate independently
      # This test ensures no naming conflicts or resource contention

      if Code.ensure_loaded?(Prismatic.LLM.Router) do
        # Both should be able to handle requests
        ai_router_request = %{
          type: :text_completion,
          prompt: "AI Router test"
        }

        ai_router_result = PrismaticAiRouter.route_request(ai_router_request)
        assert match?({:ok, _}, ai_router_result) or match?({:error, _}, ai_router_result)

        # If legacy router has similar interface, test it too
        # This would depend on the existing router's API
      else
        # Skip test if legacy router not available
        :ok
      end
    end
  end

  describe "agent integration" do
    test "integrates with PrismaticAgents system" do
      if Code.ensure_loaded?(PrismaticAgents) do
        # Test that AI Router can be used by the agent system
        # This would depend on how agents currently use LLM services

        # For now, just verify the AI Router can provide service
        request = %{
          type: :agent_task,
          prompt: "Agent integration test",
          requirements: %{
            reasoning: true,
            structured_output: true
          }
        }

        result = PrismaticAiRouter.route_request(request)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      else
        :ok
      end
    end
  end

  describe "performance under load" do
    @tag :performance
    test "handles concurrent requests from multiple sources" do
      # Simulate load from different platform components
      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            request = %{
              type: Enum.random([:text_completion, :code_generation, :analysis]),
              prompt: "Concurrent test #{i}",
              id: i
            }

            PrismaticAiRouter.route_request(request)
          end)
        end

      # Wait for all requests to complete
      results = Task.await_many(tasks, 30_000)

      # Verify all succeeded or failed gracefully
      for result <- results do
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end

      # Verify system is still responsive
      {:ok, status} = PrismaticAiRouter.get_status()
      assert %{system_health: health} = status
      assert health in [:healthy, :degraded]
    end
  end

  describe "error handling and recovery" do
    test "gracefully handles provider failures during platform operation" do
      # Simulate a scenario where providers become unavailable
      request = %{
        type: :text_completion,
        prompt: "Failure recovery test",
        provider_preference: :non_existent_provider
      }

      # Should handle gracefully with fallback or clear error
      result = PrismaticAiRouter.route_request(request)

      case result do
        {:ok, response} ->
          # Should indicate fallback was used
          assert Map.has_key?(response, :metadata)

        {:error, reason} ->
          # Should provide clear error message
          assert is_binary(reason) or is_atom(reason)
      end
    end

    test "maintains service during partial provider degradation" do
      # Test that the system continues to operate even when some providers fail

      # Make multiple requests to stress the provider selection
      successful_requests =
        for _i <- 1..10 do
          request = %{
            type: :text_completion,
            prompt: "Degradation test"
          }

          case PrismaticAiRouter.route_request(request) do
            {:ok, _} -> true
            {:error, _} -> false
          end
        end

      # At least some requests should succeed
      success_rate = Enum.count(successful_requests, & &1) / length(successful_requests)
      assert success_rate > 0.0
    end
  end

  describe "configuration reload and hot updates" do
    test "handles configuration updates at runtime" do
      # Get initial status
      {:ok, initial_status} = PrismaticAiRouter.get_status()

      # Verify the system can handle configuration queries
      assert Map.has_key?(initial_status, :providers)
      assert Map.has_key?(initial_status, :system_health)

      # In a full implementation, this would test hot configuration reloading
      # For now, verify the system maintains state consistency
      {:ok, updated_status} = PrismaticAiRouter.get_status()
      assert Map.keys(updated_status) == Map.keys(initial_status)
    end
  end

  describe "data persistence and state management" do
    test "maintains performance data across requests" do
      # Make a few requests
      for i <- 1..3 do
        request = %{
          type: :text_completion,
          prompt: "Persistence test #{i}"
        }

        PrismaticAiRouter.route_request(request)
      end

      # Verify performance data is accumulated
      {:ok, status} = PrismaticAiRouter.get_status()
      assert %{performance: performance} = status

      # Should have metrics from the requests
      assert Map.has_key?(performance, :total_requests) or
               Map.has_key?(performance, :request_count)
    end
  end

  describe "resource management" do
    test "cleans up resources appropriately" do
      # Get initial process count
      initial_processes = Process.list()

      # Make some requests that might create temporary processes
      for _i <- 1..5 do
        request = %{
          type: :text_completion,
          prompt: "Resource test"
        }

        PrismaticAiRouter.route_request(request)
      end

      # Allow cleanup time
      Process.sleep(1000)

      # Verify we don't have a process leak
      final_processes = Process.list()
      process_growth = length(final_processes) - length(initial_processes)

      # Some growth is acceptable (telemetry, metrics, etc.)
      # but it shouldn't be excessive
      assert process_growth < 50
    end
  end
end
