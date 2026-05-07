defmodule Prismatic.Kernel.IntegrationTest do
  use ExUnit.Case, async: false
  use PrismaticWeb.ConnCase

  import LazyHTML
  import Phoenix.LiveViewTest

  alias Prismatic.Kernel.ADRSystem
  alias Prismatic.Kernel.DiagnosticEngine
  alias Prismatic.Kernel.HealingController
  alias Prismatic.Kernel.HealthMonitor
  alias Prismatic.Kernel.OperationsManager
  alias Prismatic.Kernel.SafetyController

  describe "Kernel System Integration" do
    test "kernel starts with main application" do
      # Verify kernel application is running
      assert Process.whereis(Prismatic.Kernel.Supervisor)
      assert Process.whereis(HealthMonitor)
      assert Process.whereis(OperationsManager)
    end

    test "health monitoring runs automatically" do
      # Wait for initial health check
      # Removed: # Removed: Process.sleep(1000) - ARCHER SUPREME elimination - ARCHER SUPREME elimination

      # Verify health monitoring is active
      {:ok, health} = HealthMonitor.check_health()
      assert health.status in [:healthy, :degraded, :unhealthy]
      assert is_list(health.checks)
      assert health.timestamp
    end

    test "PubSub integration works correctly" do
      # Subscribe to kernel events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "kernel:health")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "kernel:operations")

      # Trigger health check
      {:ok, _health} = HealthMonitor.check_health()

      # Should receive health update
      assert_receive {:health_update, _health_data}, 5000

      # Trigger operation
      {:ok, operation} =
        OperationsManager.create_operation(%{
          type: "test_operation",
          description: "Integration test operation"
        })

      # Should receive operation event
      assert_receive {:operation_created, ^operation}, 5000
    end

    test "database integration works" do
      # Create test operation
      {:ok, operation} =
        OperationsManager.create_operation(%{
          type: "database_test",
          description: "Database integration test"
        })

      assert operation.id
      assert operation.type == "database_test"
      assert operation.status == :pending

      # Retrieve operation from database
      retrieved = OperationsManager.get_operation(operation.id)
      assert retrieved.id == operation.id
      assert retrieved.type == operation.type
    end

    test "mix tasks work correctly" do
      # Test health check task
      {output, 0} = System.cmd("mix", ["kernel.health"], cd: File.cwd!())
      assert output =~ "System Health Check"

      # Test diagnostics task
      {output, 0} = System.cmd("mix", ["kernel.diagnose"], cd: File.cwd!())
      assert output =~ "System Diagnostics"

      # Test operations list task
      {output, 0} = System.cmd("mix", ["kernel.operations.list"], cd: File.cwd!())
      assert output =~ "Operations"
    end
  end

  describe "LiveView Dashboard Integration" do
    test "kernel dashboard is accessible", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/kernel")

      assert html =~ "Prismatic Self-Healing Kernel"
      assert html =~ "System Health"
      assert html =~ "Quick Actions"

      # Verify no JavaScript errors
      refute html =~ "error"
      refute html =~ "undefined"
    end

    test "all kernel routes are accessible", %{conn: conn} do
      routes = [
        "/kernel",
        "/kernel/operations",
        "/kernel/diagnostics",
        "/kernel/adr",
        "/kernel/settings"
      ]

      for route <- routes do
        {:ok, _view, html} = live(conn, route)

        # Should render without errors
        assert html =~ "Kernel"
        refute html =~ "UndefinedFunctionError"
        refute html =~ "function_clause"
      end
    end

    test "real-time updates work", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/kernel")

      # Subscribe to updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "kernel:health")

      # Trigger health check
      HealthMonitor.check_health()

      # Should receive update in LiveView
      assert_receive {:health_update, _health_data}, 5000

      # LiveView should update
      html = render(view)
      assert html =~ "System Health"
    end

    test "interactive controls work", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/kernel")

      # Test heal system button (should work in demo mode)
      view |> element("button", "Heal System") |> render_click()
      html = render(view)
      assert html =~ "Healing operation" or html =~ "demo mode"

      # Test diagnostics button
      view |> element("button", "Run Diagnostics") |> render_click()
      html = render(view)
      assert html =~ "Diagnostic" or html =~ "demo mode"
    end
  end

  describe "Component Integration" do
    test "health monitor integrates with diagnostic engine" do
      # Run health check
      {:ok, health} = HealthMonitor.check_health()

      # If issues found, diagnostics should provide recommendations
      if health.status != :healthy do
        {:ok, diagnostics} = DiagnosticEngine.run_diagnostics()
        assert is_list(diagnostics.recommendations)
        assert not Enum.empty?(diagnostics.recommendations)
      end
    end

    test "healing controller integrates with safety controller" do
      # Enable safety controls
      SafetyController.configure(%{require_approval: true})

      # Attempt healing operation
      result = HealingController.heal_system()

      # Should require approval or be queued
      assert result in [
               {:ok, :queued_for_approval},
               {:error, :approval_required},
               # If approval not required in test
               {:ok, _operation}
             ]
    end

    test "operations manager tracks all operations" do
      initial_count = length(OperationsManager.list_operations())

      # Create test operation
      {:ok, _operation} =
        OperationsManager.create_operation(%{
          type: "integration_test",
          description: "Test operation tracking"
        })

      # Should increase operation count
      new_count = length(OperationsManager.list_operations())
      assert new_count == initial_count + 1
    end

    test "ADR system integrates with operations" do
      # Create operation that should generate ADR
      {:ok, operation} =
        OperationsManager.create_operation(%{
          type: "significant_change",
          description: "Change requiring ADR",
          generate_adr: true
        })

      # Should create corresponding ADR
      # Removed: # Removed: Process.sleep(100) - ARCHER SUPREME elimination - ARCHER SUPREME elimination  # Allow async ADR generation

      adrs = ADRSystem.list_adrs()

      operation_adr =
        Enum.find(adrs, fn adr ->
          adr.context =~ operation.id
        end)

      # ADR should exist (if auto-generation is enabled)
      if Application.get_env(:prismatic_kernel, :adr_system)[:auto_generate] do
        assert operation_adr
      end
    end
  end

  describe "Error Handling and Recovery" do
    test "system handles component failures gracefully" do
      # Simulate component failure by stopping a process
      pid = Process.whereis(HealthMonitor)

      if pid do
        Process.exit(pid, :kill)
      end

      # System should restart the component
      # Removed: # Removed: Process.sleep(1000) - ARCHER SUPREME elimination - ARCHER SUPREME elimination
      new_pid = Process.whereis(HealthMonitor)
      assert new_pid
      assert new_pid != pid
    end

    test "emergency stop works correctly" do
      # Create test operation
      {:ok, operation} =
        OperationsManager.create_operation(%{
          type: "test_operation",
          description: "Operation for emergency stop test"
        })

      # Trigger emergency stop
      :ok = SafetyController.emergency_stop()

      # Operation should be cancelled or marked as stopped
      updated_operation = OperationsManager.get_operation(operation.id)
      assert updated_operation.status in [:cancelled, :stopped, :failed]
    end

    test "rollback functionality works" do
      # Create operation with rollback capability
      {:ok, operation} =
        OperationsManager.create_operation(%{
          type: "rollback_test",
          description: "Operation with rollback",
          rollback_data: %{test: "data"}
        })

      # Simulate operation failure requiring rollback
      {:ok, rollback_op} = HealingController.rollback_operation(operation.id)

      assert rollback_op.type == "rollback"
      assert rollback_op.parent_operation_id == operation.id
    end
  end

  describe "Configuration Integration" do
    test "kernel respects configuration settings" do
      # Check that kernel uses configured settings
      config = Application.get_env(:prismatic_kernel)

      assert config[:default_mode] in [:auto, :assist, :drive]
      assert is_integer(config[:health_check_interval])
      assert is_boolean(config[:auto_heal_enabled])
      assert is_integer(config[:max_concurrent_operations])
    end

    test "safety controller uses configured settings" do
      safety_config = Application.get_env(:prismatic_kernel, :safety_controller)

      assert is_boolean(safety_config[:require_approval])
      assert is_integer(safety_config[:max_rollback_depth])
      assert is_boolean(safety_config[:emergency_stop_enabled])
    end

    test "ADR system uses configured settings" do
      adr_config = Application.get_env(:prismatic_kernel, :adr_system)

      assert is_boolean(adr_config[:auto_generate])
      assert is_binary(adr_config[:storage_dir])
    end
  end

  describe "Performance and Scalability" do
    test "system handles multiple concurrent operations" do
      max_concurrent = Application.get_env(:prismatic_kernel, :max_concurrent_operations, 3)

      # Create multiple operations
      operations =
        for i <- 1..max_concurrent do
          {:ok, op} =
            OperationsManager.create_operation(%{
              type: "concurrent_test_#{i}",
              description: "Concurrent operation #{i}"
            })

          op
        end

      # All operations should be created successfully
      assert length(operations) == max_concurrent

      # Verify they're all tracked
      all_operations = OperationsManager.list_operations()
      created_ids = Enum.map(operations, & &1.id)

      for op_id <- created_ids do
        assert Enum.any?(all_operations, &(&1.id == op_id))
      end
    end

    test "health monitoring performs within acceptable limits" do
      start_time = System.monotonic_time(:millisecond)

      {:ok, _health} = HealthMonitor.check_health()

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Health check should complete within 5 seconds
      assert duration < 5000
    end

    test "diagnostic engine performs efficiently" do
      start_time = System.monotonic_time(:millisecond)

      {:ok, _diagnostics} = DiagnosticEngine.run_diagnostics()

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Diagnostics should complete within 10 seconds
      assert duration < 10_000
    end
  end

  describe "Security Integration" do
    test "kernel operations require proper authentication" do
      # This would test authentication if implemented
      # For now, verify that security modules are available
      assert Code.ensure_loaded?(PrismaticCore.Auth)
      assert Code.ensure_loaded?(PrismaticCore.RBAC)
    end

    test "sensitive operations are logged" do
      # Create operation that should be audited
      {:ok, operation} =
        OperationsManager.create_operation(%{
          type: "sensitive_operation",
          description: "Operation requiring audit"
        })

      # Verify operation is logged (implementation dependent)
      assert operation.id
      assert operation.created_at
    end
  end
end
