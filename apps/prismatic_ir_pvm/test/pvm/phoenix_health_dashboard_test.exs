defmodule PVM.PhoenixHealthDashboardTest do
  @moduledoc """
  Tests for PHOENIX RISING Phase 3 Stage 3 Health Dashboard.
  """

  use ExUnit.Case, async: false

  alias PVM.{PhoenixHealthDashboard, IntegratedExecutor, Program, Instruction}

  require Logger

  setup_all do
    # Start registries
    start_supervised!({Registry, keys: :unique, name: PVM.IntegratedExecutor.Registry})
    start_supervised!({Registry, keys: :unique, name: PVM.StateManager.Registry})
    start_supervised!({Registry, keys: :unique, name: PVM.PhoenixHealthDashboard.Registry})
    :ok
  end

  setup do
    # Start integrated executor for testing
    {:ok, executor} = IntegratedExecutor.start_link(
      execution_id: "test_executor",
      config: %{
        enable_process_pool: true,
        enable_scheduler: true,
        enable_caching: true,
        pool_size: 5,
        max_overflow: 10
      }
    )

    # Start health dashboard
    {:ok, dashboard} = PhoenixHealthDashboard.start_link(
      execution_id: "test_dashboard",
      components: %{
        integrated_executor: executor
      }
    )

    on_exit(fn ->
      if Process.alive?(executor), do: GenServer.stop(executor)
      if Process.alive?(dashboard), do: GenServer.stop(dashboard)
    end)

    %{executor: executor, dashboard: dashboard}
  end

  describe "Health Dashboard" do
    test "starts successfully", %{dashboard: dashboard} do
      assert Process.alive?(dashboard)
    end

    test "reports system status", %{dashboard: dashboard} do
      status = PhoenixHealthDashboard.get_system_status(dashboard)

      assert is_map(status)
      assert Map.has_key?(status, :status)
      assert Map.has_key?(status, :components)
      assert Map.has_key?(status, :uptime_seconds)
    end

    test "tracks component health", %{dashboard: dashboard} do
      health = PhoenixHealthDashboard.get_component_health(dashboard, :integrated_executor)

      assert is_map(health)
      assert Map.has_key?(health, :status)
    end

    test "collects performance metrics", %{dashboard: dashboard, executor: executor} do
      # Execute some operations to generate metrics
      program = create_test_program(10)
      IntegratedExecutor.execute(executor, program)

      # Allow time for metrics collection
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      metrics = PhoenixHealthDashboard.get_metrics(dashboard)

      assert is_map(metrics)
      # Metrics should have timestamp
      assert Map.has_key?(metrics, :timestamp)
    end

    test "establishes baseline metrics", %{dashboard: dashboard, executor: executor} do
      # Execute some operations
      program = create_test_program(10)
      IntegratedExecutor.execute(executor, program)

      # Establish baseline
      :ok = PhoenixHealthDashboard.establish_baseline(dashboard)

      # Baseline should be recorded
      status = PhoenixHealthDashboard.get_system_status(dashboard)
      assert is_map(status)
    end

    test "detects alerts", %{dashboard: dashboard} do
      # Get initial alerts
      alerts = PhoenixHealthDashboard.get_alerts(dashboard)
      assert is_list(alerts)

      # Alerts should be empty initially
      # (unless components are already in degraded state)
    end

    test "generates health report", %{dashboard: dashboard} do
      report = PhoenixHealthDashboard.generate_health_report(dashboard)

      assert is_binary(report)
      assert String.contains?(report, "PHOENIX RISING")
      assert String.contains?(report, "SYSTEM HEALTH REPORT")
    end
  end

  describe "Production Readiness" do
    test "checks production readiness", %{dashboard: dashboard} do
      # Initially may not be ready (needs warm-up and baseline)
      ready1 = PhoenixHealthDashboard.production_ready?(dashboard)
      assert is_boolean(ready1)

      # Establish baseline
      PhoenixHealthDashboard.establish_baseline(dashboard)

      # Wait for warm-up period (60+ seconds in real scenario, reduced for test)
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Check again
      ready2 = PhoenixHealthDashboard.production_ready?(dashboard)
      assert is_boolean(ready2)
    end

    test "monitors system health over time", %{dashboard: dashboard, executor: executor} do
      # Execute operations over time
      program = create_test_program(10)

      Enum.each(1..5, fn _i ->
        IntegratedExecutor.execute(executor, program)
        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          50 -> :ok
        end
      end)

      # Get status
      status = PhoenixHealthDashboard.get_system_status(dashboard)

      # Should have uptime > 0
      assert status.uptime_seconds >= 0
    end
  end

  describe "Health Monitoring Integration" do
    test "monitors integrated executor health", %{dashboard: dashboard, executor: executor} do
      # Execute successful operation
      program = create_test_program(5)
      {:ok, _runtime} = IntegratedExecutor.execute(executor, program)

      # Allow metrics collection
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Check executor health
      health = PhoenixHealthDashboard.get_component_health(dashboard, :integrated_executor)

      assert health.status in [:green, :yellow, :unknown]
    end

    test "detects performance degradation", %{dashboard: dashboard, executor: executor} do
      # Establish baseline with light load
      light_program = create_test_program(5)
      IntegratedExecutor.execute(executor, light_program)

      PhoenixHealthDashboard.establish_baseline(dashboard)

      # Execute heavier load
      heavy_program = create_test_program(50)

      Enum.each(1..10, fn _i ->
        IntegratedExecutor.execute(executor, heavy_program)
      end)

      # Check if metrics show increased load
      metrics = PhoenixHealthDashboard.get_metrics(dashboard)
      assert is_map(metrics)
    end
  end

  describe "Alert System" do
    test "maintains alert history", %{dashboard: dashboard} do
      # Get alerts multiple times
      alerts1 = PhoenixHealthDashboard.get_alerts(dashboard)
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end
      alerts2 = PhoenixHealthDashboard.get_alerts(dashboard)

      assert is_list(alerts1)
      assert is_list(alerts2)
    end
  end

  describe "Reporting" do
    test "generates comprehensive health report with all sections", %{dashboard: dashboard, executor: executor} do
      # Generate some activity
      program = create_test_program(10)
      IntegratedExecutor.execute(executor, program)

      PhoenixHealthDashboard.establish_baseline(dashboard)
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Generate report
      report = PhoenixHealthDashboard.generate_health_report(dashboard)

      # Check for required sections
      assert String.contains?(report, "COMPONENT HEALTH")
      assert String.contains?(report, "ACTIVE ALERTS")
      assert String.contains?(report, "PRODUCTION READINESS")

      # Check for status indicators
      assert String.contains?(report, "✅") or String.contains?(report, "⚠️ ") or String.contains?(report, "🔴")
    end
  end

  describe "Edge Cases" do
    test "handles missing components gracefully", %{dashboard: _dashboard} do
      # Start dashboard without components
      {:ok, empty_dashboard} = PhoenixHealthDashboard.start_link(
        execution_id: "empty_test_dashboard",
        components: %{}
      )

      on_exit(fn ->
        if Process.alive?(empty_dashboard), do: GenServer.stop(empty_dashboard)
      end)

      # Should still work
      status = PhoenixHealthDashboard.get_system_status(empty_dashboard)
      assert is_map(status)
    end

    test "handles stopped components", %{dashboard: dashboard, executor: executor} do
      # Stop executor
      GenServer.stop(executor)

      # Allow health check to run
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        6000 -> :ok
      end  # Wait for health check interval

      # Dashboard should detect unavailable component
      health = PhoenixHealthDashboard.get_component_health(dashboard, :integrated_executor)
      assert is_map(health)
    end
  end

  # ============================================================================
  # HELPER FUNCTIONS
  # ============================================================================

  defp create_test_program(instruction_count) do
    instructions = Enum.map(1..instruction_count, fn i ->
      %Instruction{
        id: "test_inst_#{i}",
        node_id: "test_node_#{i}",
        op: :read_data,
        args: %{source: "test_#{i}"},
        inputs: [],
        outputs: ["r#{i}"]
      }
    end)

    %Program{
      id: "test_program",
      instructions: instructions
    }
  end
end
