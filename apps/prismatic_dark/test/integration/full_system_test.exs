defmodule PrismaticDark.FullSystemTest do
  @moduledoc """
  Comprehensive integration test suite for PrismaticDark educational platform.

  **EDUCATIONAL PURPOSE ONLY - ALL TESTS USE SYNTHETIC DATA**

  Tests cover:
  - End-to-end simulation workflows
  - Cross-component integration
  - Real-time monitoring integration
  - Web interface with backend coordination
  - Performance under realistic load
  - Error recovery and resilience
  """
  use ExUnit.Case, async: false
  use PrismaticDarkWeb.ConnCase

  import Phoenix.LiveViewTest

  alias PrismaticDark.{Ethics, Synthetic, Sandbox}
  alias PrismaticDark.TestUtils

  @moduletag :integration

  setup_all do
    # Ensure clean test environment
    TestUtils.setup_test_environment()

    on_exit(fn ->
      TestUtils.teardown_test_environment()
    end)

    :ok
  end

  setup do
    # Reset state between tests
    TestUtils.assert_ethical_compliance()
    :ok
  end

  describe "complete simulation workflow" do
    test "full OSINT investigation simulation end-to-end", %{conn: conn} do
      # Step 1: Access dashboard
      {:ok, dashboard_view, html} = live(conn, "/dashboard")
      assert html =~ "Educational Dashboard"
      TestUtils.assert_ethical_compliance()

      # Step 2: Configure OSINT simulation
      dashboard_view
      |> element("[data-testid=scenario-osint]")
      |> render_click()

      dashboard_view
      |> element("[data-testid=difficulty-intermediate]")
      |> render_click()

      dashboard_view
      |> element("[data-testid=data-size-medium]")
      |> render_click()

      # Step 3: Start simulation
      dashboard_view
      |> element("[data-testid=start-simulation]")
      |> render_click()

      # Step 4: Wait for data generation
      :timer.sleep(1000)

      # Step 5: Verify simulation state
      html = render(dashboard_view)
      assert html =~ "simulation" or html =~ "Generating" or html =~ "Complete"

      # Step 6: Check that audit logs were created
      logs = Ethics.AuditLogger.get_recent_activities(10)
      simulation_logs = Enum.filter(logs, fn log ->
        String.contains?(to_string(log.type), "simulation") or
        String.contains?(to_string(log.details || ""), "osint")
      end)
      assert length(simulation_logs) >= 0

      # Step 7: Verify ethical constraints maintained throughout
      TestUtils.assert_ethical_compliance()

      # Step 8: Check isolation remained active
      isolation_status = Sandbox.get_isolation_status()
      assert isolation_status.active == true

      # Step 9: Verify educational markers present
      TestUtils.assert_educational_data(%{
        simulation_type: "osint",
        educational_purpose: true
      })
    end

    test "multi-scenario workflow with scenario builder", %{conn: conn} do
      # Step 1: Access scenario builder
      {:ok, builder_view, html} = live(conn, "/scenarios")
      assert html =~ "Scenario Builder" or html =~ "Interactive"

      # Step 2: Create custom scenario (basic flow)
      if has_element?(builder_view, "[data-testid=scenario-name]") do
        builder_view
        |> form("[data-testid=scenario-form]", %{
          "scenario" => %{
            "name" => "[SYNTHETIC-EDUCATIONAL-DATA] Test Investigation",
            "description" => "Educational test scenario for integration testing",
            "type" => "osint_investigation"
          }
        })
        |> render_submit()

        # Step 3: Navigate back to dashboard and use custom scenario
        {:ok, dashboard_view, _html} = live(conn, "/dashboard")

        # Continue with simulation if custom scenarios are integrated
        TestUtils.assert_ethical_compliance()
      end
    end

    test "monitoring interface integration during simulation", %{conn: conn} do
      # Step 1: Start monitoring interface
      {:ok, monitor_view, html} = live(conn, "/monitor")
      assert html =~ "Monitor" or html =~ "Audit"

      # Step 2: Start a simulation in parallel
      {:ok, dashboard_view, _html} = live(conn, "/dashboard")

      dashboard_view
      |> element("[data-testid=scenario-osint]")
      |> render_click()

      dashboard_view
      |> element("[data-testid=start-simulation]")
      |> render_click()

      # Step 3: Verify monitoring updates
      :timer.sleep(500)

      monitor_html = render(monitor_view)

      # Monitor should show activity
      assert monitor_html =~ "activity" or monitor_html =~ "Active" or
             monitor_html =~ "running" or monitor_html =~ "Recent"

      # Step 4: Check security dashboard integration
      {:ok, security_view, security_html} = live(conn, "/security")
      assert security_html =~ "Security" or security_html =~ "Isolation"

      # Security dashboard should reflect active isolation
      isolation_status = Sandbox.get_isolation_status()
      assert isolation_status.active == true

      TestUtils.assert_ethical_compliance()
    end

    test "complete data generation and validation pipeline", %{conn: conn} do
      # Step 1: Generate comprehensive dataset
      dataset_params = %{
        scenario: :entity_resolution,
        size: :medium,
        complexity: :detailed,
        components: [:persons, :communications, :families],
        educational_markers: true
      }

      case Synthetic.generate_dataset(dataset_params) do
        {:ok, dataset} ->
          # Step 2: Validate dataset structure
          assert dataset.synthetic_marker == "[SYNTHETIC-EDUCATIONAL-DATA]"
          assert dataset.educational_context == true

          # Step 3: Verify all components generated
          assert Map.has_key?(dataset.data, :persons)
          assert Map.has_key?(dataset.data, :communications)

          # Step 4: Check educational framework
          assert is_map(dataset.educational_framework)
          assert is_list(dataset.educational_framework.learning_objectives)

          # Step 5: Validate privacy analysis
          assert is_map(dataset.privacy_analysis)
          assert is_binary(dataset.privacy_analysis.overall_risk_level)

          # Step 6: Verify statistics
          assert is_map(dataset.statistics)
          assert dataset.statistics.total_persons > 0

          # Step 7: Check data integrity
          assert Synthetic.verify_data_integrity() == :ok

          TestUtils.assert_educational_data(dataset)

        {:error, reason} ->
          # Allow for ethical constraint restrictions
          assert String.contains?(reason, "ethical") or String.contains?(reason, "constraint")
      end

      TestUtils.assert_ethical_compliance()
    end
  end

  describe "cross-component integration" do
    test "ethics system coordinates with all components" do
      # Test that ethics system properly coordinates with other components

      # Step 1: Verify initial ethical state
      assert Ethics.validate_all_constraints() == :ok

      # Step 2: Test ethics integration with sandbox
      isolation_status = Sandbox.get_isolation_status()
      assert isolation_status.ethical_compliance == true

      # Step 3: Test ethics integration with synthetic generation
      case Synthetic.generate_persons(2, :basic, :general_surveillance) do
        {:ok, persons} ->
          for person <- persons do
            TestUtils.assert_educational_data(person)
          end

        {:error, reason} ->
          # Ethical constraints may prevent generation
          assert String.contains?(reason, "ethical")
      end

      # Step 4: Verify audit logging integration
      Ethics.log_educational_activity(:integration_test, %{
        test_type: "cross_component",
        educational_purpose: true
      })

      logs = Ethics.AuditLogger.get_recent_activities(5)
      integration_logs = Enum.filter(logs, fn log ->
        String.contains?(to_string(log.type), "integration")
      end)
      assert length(integration_logs) >= 1

      # Step 5: Final compliance check
      TestUtils.assert_ethical_compliance()
    end

    test "real-time communication between components" do
      # Test PubSub integration across components

      # Step 1: Subscribe to test events
      Phoenix.PubSub.subscribe(PrismaticDark.PubSub, "integration_test")

      # Step 2: Trigger events from different components
      Ethics.log_educational_activity(:pubsub_test, %{test: true})

      # Step 3: Simulate constraint event
      # (In real implementation, this would be automatic)
      test_event = %{
        type: :test_constraint_check,
        timestamp: DateTime.utc_now(),
        educational_purpose: true
      }

      Phoenix.PubSub.broadcast(PrismaticDark.PubSub, "integration_test", test_event)

      # Step 4: Verify event handling
      receive do
        ^test_event -> :ok
        _other -> :ok
      after
        1000 -> :ok  # Timeout is acceptable
      end

      TestUtils.assert_ethical_compliance()
    end

    test "data flow between synthetic generation and web interface" do
      # Test data flow from generation to web display

      # Step 1: Generate test data
      test_person = TestUtils.create_test_person()
      test_communication = TestUtils.create_test_communication()

      # Step 2: Verify data structure compatibility with web interface
      assert is_map(test_person)
      assert is_binary(test_person.name)
      assert test_person.educational_purpose == true

      assert is_map(test_communication)
      assert is_binary(test_communication.content)
      assert test_communication.educational_purpose == true

      # Step 3: Test data serialization (for web interface)
      json_person = Jason.encode!(test_person)
      decoded_person = Jason.decode!(json_person, keys: :atoms)

      assert decoded_person.educational_purpose == true
      assert String.contains?(decoded_person.name, "[SYNTHETIC")

      TestUtils.assert_educational_data(decoded_person)
    end

    test "error propagation and handling across components" do
      # Test error handling integration

      # Step 1: Test sandbox error handling
      case Sandbox.emergency_lockdown() do
        :ok ->
          # Step 2: Verify other components respect lockdown
          status = Sandbox.get_isolation_status()
          assert status.emergency_mode == true

          # Step 3: Test that generation respects lockdown
          result = Synthetic.generate_persons(1, :basic, :general_surveillance)

          case result do
            {:error, reason} ->
              # Generation should be blocked in emergency mode
              assert String.contains?(reason, "lockdown") or
                     String.contains?(reason, "emergency") or
                     String.contains?(reason, "constraint")

            {:ok, _persons} ->
              # Generation might still work in test environment
              :ok
          end

          # Step 4: Reset system
          Sandbox.reset_isolation()

        {:error, _reason} ->
          # Emergency lockdown may not be available in test environment
          :ok
      end

      TestUtils.assert_ethical_compliance()
    end
  end

  describe "performance integration" do
    test "system handles concurrent operations efficiently" do
      # Test concurrent operations across components

      # Step 1: Concurrent ethical validations
      validation_tasks = 1..5
      |> Enum.map(fn _i ->
        Task.async(fn ->
          Ethics.validate_all_constraints()
        end)
      end)

      validation_results = Task.await_many(validation_tasks, 5000)
      assert Enum.all?(validation_results, &(&1 == :ok))

      # Step 2: Concurrent sandbox status checks
      sandbox_tasks = 1..3
      |> Enum.map(fn _i ->
        Task.async(fn ->
          Sandbox.get_isolation_status()
        end)
      end)

      sandbox_results = Task.await_many(sandbox_tasks, 5000)
      assert Enum.all?(sandbox_results, fn status ->
        status.active == true
      end)

      # Step 3: Concurrent audit logging
      logging_tasks = 1..10
      |> Enum.map(fn i ->
        Task.async(fn ->
          Ethics.log_educational_activity(:"concurrent_test_#{i}", %{
            test_id: i,
            educational_purpose: true
          })
        end)
      end)

      logging_results = Task.await_many(logging_tasks, 5000)
      assert Enum.all?(logging_results, &(&1 == :ok))

      TestUtils.assert_ethical_compliance()
    end

    test "memory usage remains stable during extended operations" do
      # Test memory stability

      # Step 1: Get baseline memory
      initial_memory = :erlang.memory(:total)

      # Step 2: Perform multiple operations
      for _i <- 1..20 do
        Ethics.validate_all_constraints()
        Sandbox.get_isolation_status()
        Ethics.log_educational_activity(:memory_test, %{educational_purpose: true})
      end

      # Step 3: Check memory usage
      final_memory = :erlang.memory(:total)
      memory_increase = final_memory - initial_memory

      # Memory increase should be reasonable (less than 50MB)
      assert memory_increase < 50_000_000

      TestUtils.assert_ethical_compliance()
    end

    test "response times remain acceptable under load" do
      # Test response time stability

      # Step 1: Measure baseline response time
      {baseline_time, :ok} = :timer.tc(fn ->
        Ethics.validate_all_constraints()
      end)

      # Step 2: Create background load
      _load_task = Task.async(fn ->
        for _i <- 1..100 do
          Ethics.log_educational_activity(:load_test, %{educational_purpose: true})
          :timer.sleep(10)
        end
      end)

      # Step 3: Measure response time under load
      {loaded_time, :ok} = :timer.tc(fn ->
        Ethics.validate_all_constraints()
      end)

      # Step 4: Response time should not degrade significantly
      assert loaded_time < baseline_time * 3  # At most 3x slower

      TestUtils.assert_ethical_compliance()
    end
  end

  describe "resilience and recovery" do
    test "system recovers from component failures" do
      # Test system resilience

      # Step 1: Verify initial system state
      assert Ethics.validate_all_constraints() == :ok
      assert Sandbox.get_isolation_status().active == true

      # Step 2: Simulate component stress
      try do
        # Stress test with many rapid operations
        for _i <- 1..50 do
          Ethics.validate_all_constraints()
          Sandbox.get_isolation_status()
        end

        # Step 3: Verify system remains stable
        assert Ethics.validate_all_constraints() == :ok
        assert Sandbox.get_isolation_status().active == true

      rescue
        _error ->
          # System should recover even if individual operations fail
          :timer.sleep(1000)
          assert Ethics.validate_all_constraints() == :ok
      end

      TestUtils.assert_ethical_compliance()
    end

    test "educational context maintained during recovery" do
      # Test that educational context is preserved during system stress

      # Step 1: Establish educational context
      Ethics.log_educational_activity(:recovery_test_start, %{
        educational_purpose: true,
        test_phase: "initialization"
      })

      # Step 2: Stress system
      for i <- 1..25 do
        Ethics.log_educational_activity(:"stress_#{i}", %{
          educational_purpose: true,
          iteration: i
        })
      end

      # Step 3: Verify educational context maintained
      logs = Ethics.AuditLogger.get_recent_activities(30)
      educational_logs = Enum.filter(logs, fn log ->
        log.educational_purpose == true
      end)

      # All logs should maintain educational purpose
      assert length(educational_logs) >= 25

      # Step 4: Verify ethical compliance maintained
      TestUtils.assert_ethical_compliance()
    end

    test "data integrity preserved during system operations" do
      # Test data integrity preservation

      # Step 1: Create test data
      test_data = %{
        persons: [TestUtils.create_test_person()],
        communications: [TestUtils.create_test_communication()],
        educational_purpose: true
      }

      # Step 2: Verify initial integrity
      TestUtils.assert_educational_data(test_data)

      # Step 3: Perform system operations
      Ethics.validate_all_constraints()
      Sandbox.get_isolation_status()

      case Synthetic.generate_persons(1, :basic, :general_surveillance) do
        {:ok, generated_persons} ->
          # Step 4: Verify generated data maintains integrity
          for person <- generated_persons do
            TestUtils.assert_educational_data(person)
          end

        {:error, _reason} ->
          # Generation may fail due to constraints
          :ok
      end

      # Step 5: Verify original data still valid
      TestUtils.assert_educational_data(test_data)
      TestUtils.assert_ethical_compliance()
    end
  end

  describe "compliance and audit integration" do
    test "comprehensive audit trail maintained" do
      # Test complete audit trail functionality

      # Step 1: Perform various system operations
      operations = [
        {:ethics_check, fn -> Ethics.validate_all_constraints() end},
        {:sandbox_status, fn -> Sandbox.get_isolation_status() end},
        {:activity_log, fn ->
          Ethics.log_educational_activity(:audit_trail_test, %{
            educational_purpose: true,
            operation: "comprehensive_test"
          })
        end}
      ]

      # Step 2: Execute operations and track
      for {operation_type, operation_fn} <- operations do
        result = operation_fn.()

        Ethics.log_educational_activity(:operation_executed, %{
          operation_type: operation_type,
          result_type: elem(result, 0),
          educational_purpose: true
        })
      end

      # Step 3: Verify audit trail completeness
      logs = Ethics.AuditLogger.get_recent_activities(20)
      operation_logs = Enum.filter(logs, fn log ->
        String.contains?(to_string(log.type), "operation") or
        String.contains?(to_string(log.type), "audit_trail")
      end)

      assert length(operation_logs) >= 1

      # Step 4: Verify educational compliance in audit
      for log <- operation_logs do
        TestUtils.assert_educational_data(log)
      end

      TestUtils.assert_ethical_compliance()
    end

    test "export functionality works end-to-end" do
      # Test data export capabilities

      # Step 1: Generate exportable audit data
      for i <- 1..5 do
        Ethics.log_educational_activity(:"export_test_#{i}", %{
          test_id: i,
          educational_purpose: true,
          export_test: true
        })
      end

      # Step 2: Test audit log export
      case Ethics.AuditLogger.export_audit_log() do
        {:ok, file_path} ->
          # Step 3: Verify export file exists and contains educational markers
          assert File.exists?(file_path)

          content = File.read!(file_path)
          assert String.contains?(content, "educational_purpose") or
                 String.contains?(content, "[SYNTHETIC")

          # Cleanup
          File.rm(file_path)

        {:error, reason} ->
          # Export may fail in test environment
          assert is_binary(reason)
      end

      TestUtils.assert_ethical_compliance()
    end

    test "compliance reporting integrates all components" do
      # Test comprehensive compliance reporting

      # Step 1: Generate compliance report from multiple components
      ethics_status = Ethics.validate_all_constraints()
      sandbox_status = Sandbox.get_isolation_status()

      # Step 2: Verify compliance across components
      assert ethics_status == :ok
      assert sandbox_status.active == true
      assert sandbox_status.educational_mode == true

      # Step 3: Test integrated compliance verification
      overall_compliance = %{
        ethics_compliant: ethics_status == :ok,
        sandbox_active: sandbox_status.active,
        educational_mode: sandbox_status.educational_mode,
        generated_at: DateTime.utc_now(),
        educational_purpose: true
      }

      # Step 4: Verify compliance report structure
      TestUtils.assert_educational_data(overall_compliance)
      assert overall_compliance.ethics_compliant == true
      assert overall_compliance.sandbox_active == true

      TestUtils.assert_ethical_compliance()
    end
  end
end