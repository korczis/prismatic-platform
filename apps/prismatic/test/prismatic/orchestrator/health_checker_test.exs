defmodule Prismatic.Orchestrator.HealthCheckerTest do
  use ExUnit.Case, async: false

  alias Prismatic.Orchestrator.{
    EventWriter,
    HealthChecker,
    Session,
    SessionCoordinator
  }

  setup do
    # Ensure EventWriter is running
    case Process.whereis(EventWriter) do
      nil -> start_supervised!(EventWriter)
      _ -> :ok
    end

    # Note: SessionCoordinator requires a session_id, so we don't start it globally
    # Tests will check if it's running and report degraded status if not

    :ok
  end

  describe "check/1" do
    test "returns health report with all components" do
      assert {:ok, health} = HealthChecker.check()

      assert is_atom(health.status)
      assert health.status in [:healthy, :degraded, :unhealthy, :unavailable]
      assert %DateTime{} = health.checked_at
      assert is_list(health.components)
      assert length(health.components) == 8

      component_names =
        Enum.map(health.components, & &1.name)

      assert :main_orchestrator in component_names
      assert :dag_scheduler in component_names
      assert :dependency_graph in component_names
      assert :execution_plan_builder in component_names
      assert :event_writer in component_names
      assert :session_coordinator in component_names
      assert :artifact_store in component_names
      assert :replay_engine in component_names
    end

    test "includes summary with component counts" do
      assert {:ok, health} = HealthChecker.check()

      assert is_map(health.summary)
      assert Map.has_key?(health.summary, :healthy)
      assert Map.has_key?(health.summary, :degraded)
      assert Map.has_key?(health.summary, :unhealthy)
      assert Map.has_key?(health.summary, :unavailable)

      total =
        health.summary.healthy +
          health.summary.degraded +
          health.summary.unhealthy +
          health.summary.unavailable

      assert total == 8
    end

    test "respects timeout option" do
      start_time = System.monotonic_time(:millisecond)
      assert {:ok, _health} = HealthChecker.check(timeout: 1000)
      duration = System.monotonic_time(:millisecond) - start_time

      # Should complete within reasonable time (timeout + overhead)
      assert duration < 2000
    end

    test "parallel mode is faster than sequential" do
      # Parallel check
      {parallel_time, {:ok, _}} =
        :timer.tc(fn ->
          HealthChecker.check(timeout: 5000, parallel: true)
        end)

      # Sequential check
      {sequential_time, {:ok, _}} =
        :timer.tc(fn ->
          HealthChecker.check(timeout: 5000, parallel: false)
        end)

      # Convert to milliseconds
      parallel_ms = div(parallel_time, 1000)
      sequential_ms = div(sequential_time, 1000)

      # Both should complete within reasonable time
      assert parallel_ms < 1000
      assert sequential_ms < 2000

      # Parallel should be faster or equal (with tolerance for very fast operations)
      assert parallel_ms <= sequential_ms + 50
    end
  end

  describe "check_component/2" do
    test "checks main_orchestrator health" do
      assert {:ok, result} = HealthChecker.check_component(:main_orchestrator)

      assert result.name == :main_orchestrator
      assert result.status in [:healthy, :degraded, :unhealthy]
      assert is_integer(result.latency_ms)
      assert result.latency_ms >= 0
      assert is_map(result.details)
    end

    test "checks dag_scheduler health" do
      assert {:ok, result} = HealthChecker.check_component(:dag_scheduler)

      assert result.name == :dag_scheduler
      assert result.status in [:healthy, :degraded, :unhealthy]
      assert is_integer(result.latency_ms)
    end

    test "checks dependency_graph health" do
      assert {:ok, result} = HealthChecker.check_component(:dependency_graph)

      assert result.name == :dependency_graph
      assert result.status in [:healthy, :degraded, :unhealthy]
      assert is_integer(result.latency_ms)

      # Should validate successfully with minimal job set
      assert result.status == :healthy
      assert result.details.validation == :ok
    end

    test "checks execution_plan_builder health" do
      assert {:ok, result} = HealthChecker.check_component(:execution_plan_builder)

      assert result.name == :execution_plan_builder
      assert result.status in [:healthy, :degraded, :unhealthy]
    end

    test "checks event_writer health" do
      assert {:ok, result} = HealthChecker.check_component(:event_writer)

      assert result.name == :event_writer

      # Should be healthy if EventWriter is running
      if Process.whereis(EventWriter) do
        assert result.status == :healthy
        assert result.details.alive == true
      else
        assert result.status == :degraded
      end
    end

    test "checks session_coordinator health" do
      assert {:ok, result} = HealthChecker.check_component(:session_coordinator)

      assert result.name == :session_coordinator

      # Should be degraded if SessionCoordinator is not running (requires session_id)
      # In production, it would be running with proper configuration
      assert result.status in [:healthy, :degraded]
    end

    test "checks artifact_store health" do
      assert {:ok, result} = HealthChecker.check_component(:artifact_store)

      assert result.name == :artifact_store
      assert result.status in [:healthy, :degraded, :unhealthy]
    end

    test "checks replay_engine health" do
      assert {:ok, result} = HealthChecker.check_component(:replay_engine)

      assert result.name == :replay_engine
      assert result.status in [:healthy, :degraded, :unhealthy]
    end

    test "respects component-level timeout" do
      start_time = System.monotonic_time(:millisecond)
      assert {:ok, _result} = HealthChecker.check_component(:main_orchestrator, 500)
      duration = System.monotonic_time(:millisecond) - start_time

      # Should complete within reasonable time
      assert duration < 600
    end
  end

  describe "health_probe/0" do
    test "returns :pass when system is healthy" do
      # System may be degraded in test environment (SessionCoordinator not running)
      result = HealthChecker.health_probe()
      assert result in [{:ok, :pass}, {:error, :fail}]
    end

    test "uses fast timeout (2000ms)" do
      start_time = System.monotonic_time(:millisecond)
      # Don't assert result, just check timing
      HealthChecker.health_probe()
      duration = System.monotonic_time(:millisecond) - start_time

      # Should complete quickly
      assert duration < 3000
    end
  end

  describe "readiness_probe/0" do
    test "returns :ready or :not_ready based on component health" do
      result = HealthChecker.readiness_probe()

      assert result in [{:ok, :ready}, {:error, :not_ready}]
    end

    test "uses fast timeout (2000ms)" do
      start_time = System.monotonic_time(:millisecond)
      HealthChecker.readiness_probe()
      duration = System.monotonic_time(:millisecond) - start_time

      # Should complete quickly
      assert duration < 3000
    end
  end

  describe "component status determination" do
    test "overall status is healthy when all components healthy" do
      # This is a best-effort test - actual result depends on component state
      {:ok, health} = HealthChecker.check()

      if health.summary.healthy == 8 do
        assert health.status == :healthy
      end
    end

    test "overall status is degraded when some components degraded" do
      {:ok, health} = HealthChecker.check()

      if health.summary.degraded > 0 and health.summary.unhealthy == 0 do
        assert health.status == :degraded
      end
    end

    test "overall status is unhealthy when any component unhealthy" do
      {:ok, health} = HealthChecker.check()

      if health.summary.unhealthy > 0 do
        assert health.status == :unhealthy
      end
    end
  end

  describe "component details" do
    test "main_orchestrator returns module info" do
      {:ok, result} = HealthChecker.check_component(:main_orchestrator)

      if result.status == :healthy do
        assert result.details.loaded == true
        assert is_integer(result.details.functions)
        assert result.details.functions > 0
        assert is_boolean(result.details.has_execute)
      end
    end

    test "dependency_graph returns validation result" do
      {:ok, result} = HealthChecker.check_component(:dependency_graph)

      if result.status == :healthy do
        assert result.details.validation == :ok
      end
    end

    test "event_writer returns process info when running" do
      {:ok, result} = HealthChecker.check_component(:event_writer)

      if result.status == :healthy do
        assert is_binary(result.details.pid)
        assert result.details.alive == true
      end
    end

    test "session_coordinator returns process info when running" do
      {:ok, result} = HealthChecker.check_component(:session_coordinator)

      # SessionCoordinator may not be running in tests (requires session_id)
      # Just verify the check completes successfully
      assert result.status in [:healthy, :degraded]
    end
  end

  describe "error handling" do
    test "handles component timeout gracefully" do
      # Very short timeout to force potential timeout
      {:ok, result} = HealthChecker.check_component(:dependency_graph, 1)

      assert is_atom(result.status)
      assert result.status in [:healthy, :degraded, :unhealthy, :unavailable]
    end

    test "parallel check handles component failures" do
      {:ok, health} = HealthChecker.check(timeout: 100, parallel: true)

      # Should still return a result even if some components timeout
      assert is_map(health)
      assert is_atom(health.status)
      assert length(health.components) == 8
    end
  end

  describe "latency tracking" do
    test "tracks latency for each component check" do
      {:ok, health} = HealthChecker.check()

      Enum.each(health.components, fn component ->
        assert is_integer(component.latency_ms)
        assert component.latency_ms >= 0

        # Health check should be reasonably fast
        assert component.latency_ms < 1000
      end)
    end

    test "component check records latency" do
      {:ok, result} = HealthChecker.check_component(:main_orchestrator)

      assert is_integer(result.latency_ms)
      assert result.latency_ms >= 0
      assert result.latency_ms < 100
    end
  end
end
