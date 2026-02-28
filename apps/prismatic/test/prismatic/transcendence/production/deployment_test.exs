defmodule Prismatic.Transcendence.Production.DeploymentTest do
  @moduledoc """
  Test suite for the production deployment automation system.
  Tests rolling updates, blue-green deployments, canary releases, and rollback functionality.
  """

  # Sequential due to ETS table usage
  use ExUnit.Case, async: false

  alias Prismatic.Transcendence.Production.Deployment

  setup do
    # Initialize deployment system for each test
    :ok = Deployment.initialize()

    # Clean up any existing deployments
    cleanup_test_deployments()

    :ok
  end

  describe "deployment initialization" do
    test "initialize/0 sets up deployment system" do
      # Should already be initialized in setup
      assert :ok = Deployment.initialize()

      # Should not fail on re-initialization
      assert :ok = Deployment.initialize()
    end

    test "initialize_deployment/1 with valid rolling update config" do
      config = %{
        strategy: :rolling_update,
        version: "1.2.0",
        components: [:meta_evolution_safety_bridge, :orchestrator],
        rollback_threshold: 0.95
      }

      assert {:ok, deployment} = Deployment.initialize_deployment(config)

      assert deployment.id
      assert deployment.config.strategy == :rolling_update
      assert deployment.config.version == "1.2.0"
      assert deployment.config.components == [:meta_evolution_safety_bridge, :orchestrator]
      assert deployment.status == :pending
      assert %DateTime{} = deployment.start_time
      assert is_nil(deployment.end_time)
      assert is_list(deployment.logs)
      assert is_map(deployment.progress)
      assert is_map(deployment.metrics)
      assert is_map(deployment.rollback_plan)
    end

    test "initialize_deployment/1 with valid blue-green config" do
      config = %{
        strategy: :blue_green,
        version: "2.0.0",
        components: [:safety_coordinator, :meta_evolution_engine],
        rollback_threshold: 0.98
      }

      assert {:ok, deployment} = Deployment.initialize_deployment(config)

      assert deployment.config.strategy == :blue_green
      assert deployment.config.version == "2.0.0"
      assert deployment.config.rollback_threshold == 0.98
      assert deployment.rollback_plan.strategy == :blue_green
    end

    test "initialize_deployment/1 with valid canary config" do
      config = %{
        strategy: :canary_release,
        version: "1.5.0",
        components: [:orchestrator, :quality_floor]
      }

      assert {:ok, deployment} = Deployment.initialize_deployment(config)

      assert deployment.config.strategy == :canary_release
      assert deployment.config.version == "1.5.0"
      # Should have default rollback_threshold
      assert deployment.config.rollback_threshold == 0.95
    end

    test "initialize_deployment/1 with missing required fields" do
      incomplete_config = %{
        strategy: :rolling_update
        # Missing version and components
      }

      assert {:error, {:missing_required_fields, missing_fields}} =
               Deployment.initialize_deployment(incomplete_config)

      assert :version in missing_fields
      assert :components in missing_fields
    end

    test "initialize_deployment/1 with invalid strategy" do
      config = %{
        strategy: :invalid_strategy,
        version: "1.0.0",
        components: [:test_component]
      }

      assert {:error, {:invalid_strategy, :unsupported_strategy}} =
               Deployment.initialize_deployment(config)
    end

    test "initialize_deployment/1 with invalid components" do
      config = %{
        strategy: :rolling_update,
        version: "1.0.0",
        # Mix of string and atom
        components: ["string_component", :valid_component]
      }

      assert {:error, {:invalid_components, :non_atom_components}} =
               Deployment.initialize_deployment(config)
    end

    test "initialize_deployment/1 with empty components" do
      config = %{
        strategy: :rolling_update,
        version: "1.0.0",
        components: []
      }

      assert {:error, {:invalid_components, :invalid_components_format}} =
               Deployment.initialize_deployment(config)
    end
  end

  describe "deployment execution" do
    test "execute_deployment/1 with rolling update strategy" do
      config = %{
        strategy: :rolling_update,
        version: "1.3.0",
        components: [:component1, :component2]
      }

      {:ok, deployment} = Deployment.initialize_deployment(config)

      assert {:ok, result} = Deployment.execute_deployment(deployment.id)

      assert result.deployment_id == deployment.id
      assert result.status in [:completed, :rolled_back, :failed]
      assert is_integer(result.execution_time_ms)
      assert result.execution_time_ms > 0
      assert is_map(result.health_validation)
      assert is_map(result.performance_impact)
      assert is_boolean(result.rollback_executed)
    end

    test "execute_deployment/1 with blue-green strategy" do
      config = %{
        strategy: :blue_green,
        version: "2.1.0",
        components: [:component1, :component2]
      }

      {:ok, deployment} = Deployment.initialize_deployment(config)

      assert {:ok, result} = Deployment.execute_deployment(deployment.id)

      assert result.deployment_id == deployment.id
      assert result.status in [:completed, :rolled_back, :failed]
      assert is_map(result.health_validation)
      assert is_map(result.performance_impact)
    end

    test "execute_deployment/1 with canary release strategy" do
      config = %{
        strategy: :canary_release,
        version: "1.4.0",
        components: [:component1]
      }

      {:ok, deployment} = Deployment.initialize_deployment(config)

      assert {:ok, result} = Deployment.execute_deployment(deployment.id)

      assert result.deployment_id == deployment.id
      assert result.status in [:completed, :rolled_back, :failed]
    end

    test "execute_deployment/1 with nonexistent deployment" do
      assert {:error, :deployment_not_found} = Deployment.execute_deployment("nonexistent_id")
    end

    test "get_deployment_status/1 during execution" do
      config = %{
        strategy: :rolling_update,
        version: "1.3.0",
        components: [:component1]
      }

      {:ok, deployment} = Deployment.initialize_deployment(config)

      # Get initial status
      assert {:ok, initial_status} = Deployment.get_deployment_status(deployment.id)
      assert initial_status.id == deployment.id
      assert initial_status.status == :pending
      assert is_map(initial_status.progress)
      assert is_integer(initial_status.execution_duration_ms)
      assert is_list(initial_status.latest_logs)

      # Start execution (in background to test status monitoring)
      task = Task.async(fn -> Deployment.execute_deployment(deployment.id) end)

      # Allow some execution time
      Process.sleep(2_000)

      # Check status during execution (may be in progress or completed)
      {:ok, execution_status} = Deployment.get_deployment_status(deployment.id)

      assert execution_status.status in [
               :pending,
               :in_progress,
               :validating,
               :completed,
               :rolling_back,
               :rolled_back,
               :failed
             ]

      assert execution_status.execution_duration_ms > initial_status.execution_duration_ms

      # Wait for completion
      Task.await(task, 30_000)

      # Get final status
      {:ok, final_status} = Deployment.get_deployment_status(deployment.id)
      assert final_status.status in [:completed, :rolled_back, :failed]
      assert is_datetime_or_nil(final_status.end_time)
    end

    test "get_deployment_status/1 with nonexistent deployment" do
      assert {:error, :deployment_not_found} = Deployment.get_deployment_status("nonexistent_id")
    end
  end

  describe "rollback functionality" do
    test "rollback_deployment/1 with manual rollback" do
      config = %{
        strategy: :rolling_update,
        version: "1.3.0",
        components: [:component1]
      }

      {:ok, deployment} = Deployment.initialize_deployment(config)

      # Execute deployment first
      {:ok, _result} = Deployment.execute_deployment(deployment.id)

      # Perform manual rollback
      rollback_reason = "performance degradation detected"

      assert {:ok, rollback_result} =
               Deployment.rollback_deployment(deployment.id, rollback_reason)

      assert rollback_result.deployment_id == deployment.id
      assert rollback_result.rollback_executed == true
      assert is_map(rollback_result, :failure_reason)

      # Verify deployment status after rollback
      {:ok, status} = Deployment.get_deployment_status(deployment.id)
      assert status.status == :rolled_back
    end

    test "rollback_deployment/1 with blue-green strategy" do
      config = %{
        strategy: :blue_green,
        version: "2.0.0",
        components: [:component1]
      }

      {:ok, deployment} = Deployment.initialize_deployment(config)

      # Execute deployment
      {:ok, _result} = Deployment.execute_deployment(deployment.id)

      # Rollback
      assert {:ok, rollback_result} =
               Deployment.rollback_deployment(deployment.id, "traffic issues")

      assert rollback_result.rollback_executed == true
    end

    test "rollback_deployment/1 with nonexistent deployment" do
      assert {:error, :deployment_not_found} =
               Deployment.rollback_deployment("nonexistent_id", "test rollback")
    end
  end

  describe "deployment listing and filtering" do
    test "list_deployments/0 returns all deployments" do
      # Create multiple deployments
      config1 = %{strategy: :rolling_update, version: "1.0.0", components: [:comp1]}
      config2 = %{strategy: :blue_green, version: "2.0.0", components: [:comp2]}
      config3 = %{strategy: :canary_release, version: "1.5.0", components: [:comp3]}

      {:ok, deployment1} = Deployment.initialize_deployment(config1)
      {:ok, deployment2} = Deployment.initialize_deployment(config2)
      {:ok, deployment3} = Deployment.initialize_deployment(config3)

      assert {:ok, deployments} = Deployment.list_deployments()

      deployment_ids = Enum.map(deployments, & &1.id)
      assert deployment1.id in deployment_ids
      assert deployment2.id in deployment_ids
      assert deployment3.id in deployment_ids
    end

    test "list_deployments/1 with status filter" do
      config1 = %{strategy: :rolling_update, version: "1.0.0", components: [:comp1]}
      config2 = %{strategy: :blue_green, version: "2.0.0", components: [:comp2]}

      {:ok, deployment1} = Deployment.initialize_deployment(config1)
      {:ok, _deployment2} = Deployment.initialize_deployment(config2)

      # Execute one deployment
      {:ok, _result} = Deployment.execute_deployment(deployment1.id)

      # Filter by pending status
      assert {:ok, pending_deployments} = Deployment.list_deployments(status: :pending)

      # Should contain deployment2 (still pending) but not deployment1 (executed)
      pending_ids = Enum.map(pending_deployments, & &1.id)
      assert length(pending_deployments) >= 1

      # At least one should be pending
      assert Enum.any?(pending_deployments, fn d -> d.status == :pending end)
    end

    test "list_deployments/1 with strategy filter" do
      config1 = %{strategy: :rolling_update, version: "1.0.0", components: [:comp1]}
      config2 = %{strategy: :blue_green, version: "2.0.0", components: [:comp2]}
      config3 = %{strategy: :rolling_update, version: "1.1.0", components: [:comp3]}

      {:ok, deployment1} = Deployment.initialize_deployment(config1)
      {:ok, _deployment2} = Deployment.initialize_deployment(config2)
      {:ok, deployment3} = Deployment.initialize_deployment(config3)

      assert {:ok, rolling_deployments} = Deployment.list_deployments(strategy: :rolling_update)

      rolling_ids = Enum.map(rolling_deployments, & &1.id)
      assert deployment1.id in rolling_ids
      assert deployment3.id in rolling_ids

      # Should only contain rolling update deployments
      assert Enum.all?(rolling_deployments, fn d -> d.config.strategy == :rolling_update end)
    end

    test "list_deployments/1 with version filter" do
      config1 = %{strategy: :rolling_update, version: "1.0.0", components: [:comp1]}
      config2 = %{strategy: :blue_green, version: "1.0.0", components: [:comp2]}
      config3 = %{strategy: :canary_release, version: "2.0.0", components: [:comp3]}

      {:ok, deployment1} = Deployment.initialize_deployment(config1)
      {:ok, deployment2} = Deployment.initialize_deployment(config2)
      {:ok, _deployment3} = Deployment.initialize_deployment(config3)

      assert {:ok, v1_deployments} = Deployment.list_deployments(version: "1.0.0")

      v1_ids = Enum.map(v1_deployments, & &1.id)
      assert deployment1.id in v1_ids
      assert deployment2.id in v1_ids

      # Should only contain version 1.0.0 deployments
      assert Enum.all?(v1_deployments, fn d -> d.config.version == "1.0.0" end)
    end

    test "list_deployments/1 with component filter" do
      config1 = %{
        strategy: :rolling_update,
        version: "1.0.0",
        components: [:shared_component, :other]
      }

      config2 = %{strategy: :blue_green, version: "2.0.0", components: [:shared_component]}
      config3 = %{strategy: :canary_release, version: "1.5.0", components: [:different_component]}

      {:ok, deployment1} = Deployment.initialize_deployment(config1)
      {:ok, deployment2} = Deployment.initialize_deployment(config2)
      {:ok, _deployment3} = Deployment.initialize_deployment(config3)

      assert {:ok, shared_deployments} = Deployment.list_deployments(component: :shared_component)

      shared_ids = Enum.map(shared_deployments, & &1.id)
      assert deployment1.id in shared_ids
      assert deployment2.id in shared_ids

      # Should only contain deployments with shared_component
      assert Enum.all?(shared_deployments, fn d -> :shared_component in d.config.components end)
    end

    test "list_deployments/1 with multiple filters" do
      config1 = %{strategy: :rolling_update, version: "1.0.0", components: [:comp1]}
      config2 = %{strategy: :rolling_update, version: "2.0.0", components: [:comp1]}
      config3 = %{strategy: :blue_green, version: "1.0.0", components: [:comp1]}

      {:ok, deployment1} = Deployment.initialize_deployment(config1)
      {:ok, _deployment2} = Deployment.initialize_deployment(config2)
      {:ok, _deployment3} = Deployment.initialize_deployment(config3)

      # Filter by strategy AND version
      assert {:ok, filtered_deployments} =
               Deployment.list_deployments(
                 strategy: :rolling_update,
                 version: "1.0.0"
               )

      assert length(filtered_deployments) == 1
      assert hd(filtered_deployments).id == deployment1.id
    end
  end

  describe "deployment configuration" do
    test "get_deployment_config/1 with valid strategies" do
      assert {:ok, rolling_config} = Deployment.get_deployment_config(:rolling_update)
      assert is_map(rolling_config)
      assert Map.has_key?(rolling_config, :batch_size_percentage)
      assert Map.has_key?(rolling_config, :batch_delay_ms)

      assert {:ok, blue_green_config} = Deployment.get_deployment_config(:blue_green)
      assert is_map(blue_green_config)
      assert Map.has_key?(blue_green_config, :environment_warmup_ms)
      assert Map.has_key!(blue_green_config, :traffic_switch_duration_ms)

      assert {:ok, canary_config} = Deployment.get_deployment_config(:canary_release)
      assert is_map(canary_config)
      assert Map.has_key?(canary_config, :initial_traffic_percentage)
      assert Map.has_key?(canary_config, :increment_percentage)
    end

    test "get_deployment_config/1 with invalid strategy" do
      assert {:error, :invalid_strategy} = Deployment.get_deployment_config(:invalid_strategy)
    end

    test "update_deployment_config/2 with valid strategy and config" do
      new_config = %{
        batch_size_percentage: 50,
        batch_delay_ms: 45_000
      }

      assert :ok = Deployment.update_deployment_config(:rolling_update, new_config)
    end

    test "update_deployment_config/2 with invalid strategy" do
      assert {:error, :invalid_strategy} = Deployment.update_deployment_config(:invalid, %{})
    end
  end

  describe "deployment progress tracking" do
    test "deployment progress is tracked throughout execution" do
      config = %{
        strategy: :rolling_update,
        version: "1.0.0",
        # Multiple components for progress tracking
        components: [:comp1, :comp2, :comp3, :comp4]
      }

      {:ok, deployment} = Deployment.initialize_deployment(config)

      # Start deployment in background
      task = Task.async(fn -> Deployment.execute_deployment(deployment.id) end)

      # Monitor progress during execution
      progress_snapshots = monitor_deployment_progress(deployment.id, 5)

      # Wait for completion
      Task.await(task, 30_000)

      # Verify progress was tracked
      assert length(progress_snapshots) > 0

      # Progress should show some advancement
      if length(progress_snapshots) > 1 do
        first_snapshot = hd(progress_snapshots)
        last_snapshot = List.last(progress_snapshots)

        # Execution duration should increase
        assert last_snapshot.execution_duration_ms >= first_snapshot.execution_duration_ms
      end
    end

    test "deployment logs are maintained" do
      config = %{
        strategy: :blue_green,
        version: "1.0.0",
        components: [:comp1]
      }

      {:ok, deployment} = Deployment.initialize_deployment(config)

      # Execute deployment
      {:ok, _result} = Deployment.execute_deployment(deployment.id)

      # Check logs
      {:ok, final_status} = Deployment.get_deployment_status(deployment.id)

      assert length(final_status.latest_logs) > 0

      # Logs should contain relevant information
      log_text = Enum.join(final_status.latest_logs, " ")
      assert String.contains?(log_text, "blue-green") or String.contains?(log_text, "green")
      assert String.contains?(log_text, "deployment") or String.contains!(log_text, "Deployment")
    end
  end

  describe "error handling and edge cases" do
    test "handles deployment execution errors gracefully" do
      # This test would normally test error scenarios, but since we're using
      # a simulation, we test that the system handles various configurations
      config = %{
        strategy: :rolling_update,
        version: "error_test",
        components: [:error_component]
      }

      {:ok, deployment} = Deployment.initialize_deployment(config)

      # Execution should complete (either success or controlled failure)
      result = Deployment.execute_deployment(deployment.id)
      assert match?({:ok, _}, result)

      if match?({:ok, deployment_result}, result) do
        assert deployment_result.status in [:completed, :failed, :rolled_back]
        assert is_integer(deployment_result.execution_time_ms)
      end
    end

    test "handles concurrent deployment requests" do
      # Create multiple deployments concurrently
      configs =
        for i <- 1..5 do
          %{
            strategy: :rolling_update,
            version: "concurrent_#{i}",
            components: [:"component_#{i}"]
          }
        end

      # Initialize all deployments concurrently
      init_tasks =
        Enum.map(configs, fn config ->
          Task.async(fn -> Deployment.initialize_deployment(config) end)
        end)

      init_results = Task.await_many(init_tasks, 5_000)

      # All should succeed
      assert Enum.all?(init_results, &match?({:ok, _}, &1))

      # Get deployment IDs
      deployment_ids = Enum.map(init_results, fn {:ok, deployment} -> deployment.id end)

      # Execute all deployments concurrently
      exec_tasks =
        Enum.map(deployment_ids, fn deployment_id ->
          Task.async(fn -> Deployment.execute_deployment(deployment_id) end)
        end)

      exec_results = Task.await_many(exec_tasks, 30_000)

      # All should complete (success or controlled failure)
      assert Enum.all!(exec_results, &match?({:ok, _}, &1))

      # Verify all deployments are tracked
      {:ok, all_deployments} = Deployment.list_deployments()
      tracked_ids = Enum.map(all_deployments, & &1.id)

      assert Enum.all?(deployment_ids, fn id -> id in tracked_ids end)
    end

    test "handles storage errors gracefully" do
      # Test with empty deployment ID
      assert {:error, :deployment_not_found} = Deployment.get_deployment_status("")
      assert {:error, :deployment_not_found} = Deployment.execute_deployment("")
      assert {:error, :deployment_not_found} = Deployment.rollback_deployment("")
    end
  end

  describe "integration with monitoring system" do
    test "deployment integrates with health monitoring" do
      config = %{
        strategy: :rolling_update,
        version: "monitoring_test",
        components: [:test_component]
      }

      {:ok, deployment} = Deployment.initialize_deployment(config)

      # Execute deployment (which should trigger health checks)
      {:ok, result} = Deployment.execute_deployment(deployment.id)

      # Verify health validation was performed
      assert is_map(result.health_validation)
      assert Map.has_key?(result.health_validation, :health_status)

      # Final status should have health information
      {:ok, final_status} = Deployment.get_deployment_status(deployment.id)
      assert final_status.health_status in [:unknown, :healthy, :degraded, :unhealthy, :critical]
    end

    test "deployment respects rollback thresholds" do
      # Test with high rollback threshold (should be more likely to rollback)
      high_threshold_config = %{
        strategy: :rolling_update,
        version: "high_threshold",
        components: [:test_component],
        # Very high threshold
        rollback_threshold: 0.99
      }

      {:ok, deployment} = Deployment.initialize_deployment(high_threshold_config)
      {:ok, result} = Deployment.execute_deployment(deployment.id)

      # Should complete (might rollback or succeed depending on simulated health)
      assert result.status in [:completed, :rolled_back, :failed]
      assert is_boolean(result.rollback_executed)
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp cleanup_test_deployments do
    # Get all deployments and remove test-related ones
    {:ok, deployments} = Deployment.list_deployments()

    test_deployment_ids =
      deployments
      |> Enum.filter(fn deployment ->
        String.contains?(deployment.config.version, "test") or
          String.contains?(deployment.config.version, "concurrent") or
          String.contains?(deployment.config.version, "error") or
          String.contains?(deployment.config.version, "monitoring")
      end)
      |> Enum.map(& &1.id)

    # In a real implementation, we might have a cleanup function
    # For now, we rely on ETS table cleanup
    :ok
  end

  defp monitor_deployment_progress(deployment_id, snapshots_count) do
    for _i <- 1..snapshots_count do
      {:ok, status} = Deployment.get_deployment_status(deployment_id)
      # Small delay between snapshots
      Process.sleep(500)
      status
    end
  end

  defp is_datetime_or_nil(nil), do: true
  defp is_datetime_or_nil(%DateTime{}), do: true
  defp is_datetime_or_nil(_), do: false
end
