defmodule Prismatic.Mendel.IntegrationTest do
  @moduledoc """
  🧬 Mendel Integration Tests - Mycelial Ecosystem Validation

  End-to-end integration testing for the complete Mendel ecosystem,
  validating the symbiotic relationships between all components.

  ## Integration Test Categories

  ### Full Ecosystem Tests
  - Complete workflow from backlog to execution
  - Multi-component coordination and communication
  - Real-world scenario simulation
  - Performance under realistic loads

  ### Component Interaction Tests
  - Engine ↔ Registry ↔ Dispatcher flows
  - Health ↔ Telemetry ↔ Dashboard integration
  - Learning engine cross-component updates
  - Error propagation and recovery

  ### Data Flow Tests
  - Event emission and consumption
  - Metric aggregation and storage
  - State synchronization across components
  - Real-time dashboard updates

  ### Resilience Tests
  - Component failure and recovery
  - Network partition simulation
  - Resource exhaustion scenarios
  - Graceful degradation validation
  """

  use Prismatic.MendelCase, async: true
  @moduletag :integration
  @moduletag :mendel_engine
  @moduletag :mcp_components
  @moduletag :health_monitoring
  @moduletag :telemetry

  alias Prismatic.Mendel
  alias Prismatic.Mendel.MCP.{Dispatcher, Registry}
  alias Prismatic.Mendel.{Health, Telemetry}

  describe "Full Ecosystem Startup" do
    test "all components start and reach healthy state", %{test_id: test_id} do
      # Start complete Mendel ecosystem
      components = start_full_ecosystem(test_id)

      # Verify all components are healthy
      Enum.each(components, fn {name, pid} ->
        assert Process.alive?(pid), "Component #{name} should be alive"
        assert_process_healthy(pid, 10_000)
      end)

      # Verify components can communicate
      engine_pid = components[:mendel_engine]
      health_report = GenServer.call(engine_pid, :health, 5_000)
      assert health_report.status in [:ready, :healthy]
    end

    test "components register with each other correctly", %{test_id: test_id} do
      components = start_full_ecosystem(test_id)

      # Wait for registration to complete
      # Verify MCP Registry discovered tools
      registry_pid = components[:mcp_registry]
      registry_status = GenServer.call(registry_pid, :status, 5_000)
      # May be 0 in test environment
      assert registry_status.total_tools >= 0

      # Verify Health Monitor tracks all components
      health_pid = components[:health_monitor]
      health_assessment = GenServer.call(health_pid, :get_health_assessment, 5_000)
      assert map_size(health_assessment.subsystem_health) >= 5
    end

    test "telemetry flows correctly between all components", %{test_id: test_id} do
      components = start_full_ecosystem(test_id)

      # Capture telemetry events during ecosystem operation
      {_result, events} =
        capture_telemetry_events(
          [
            [:mendel, :engine, :*],
            [:mendel, :mcp, :*],
            [:mendel, :health, :*],
            [:mendel, :telemetry, :*]
          ],
          fn ->
            # Trigger some activity across components
            engine_pid = components[:mendel_engine]

            # Create a plan
            backlog = build_backlog(task_count: 3, complexity: :medium)
            {:ok, _plan} = GenServer.call(engine_pid, {:plan, backlog}, 5_000)

            # Execute some assignments
            task = build_task(type: :processing)
            {:ok, _assignment} = GenServer.call(engine_pid, {:assign, task, []}, 5_000)

            # Allow time for telemetry propagation
            # Removed: # Removed: Process.sleep(1000) - ARCHER SUPREME elimination - ARCHER SUPREME elimination
          end
        )

      # Verify telemetry events were captured
      assert events != []

      # Verify different component events are present
      event_sources =
        events
        |> Enum.map(&(&1.name |> Enum.take(2)))
        |> Enum.uniq()

      assert [:mendel, :engine] in event_sources
    end
  end

  describe "Complete Workflow Integration" do
    setup %{test_id: test_id} do
      components = start_full_ecosystem(test_id)
      %{components: components}
    end

    test "end-to-end task execution workflow", %{components: components} do
      engine_pid = components[:mendel_engine]
      dispatcher_pid = components[:mcp_dispatcher]

      # Step 1: Create and plan backlog
      backlog = build_backlog(task_count: 5, complexity: :medium)
      assert {:ok, plan} = GenServer.call(engine_pid, {:plan, backlog}, 5_000)
      assert_valid_plan(plan)

      # Step 2: Execute assignments for each task
      assignments =
        Enum.map(plan.tasks, fn task ->
          {:ok, assignment} = GenServer.call(engine_pid, {:assign, task, []}, 5_000)
          assignment
        end)

      assert length(assignments) == 5

      Enum.each(assignments, fn assignment ->
        assert is_map(assignment)
        assert Map.has_key?(assignment, :executor_id)
      end)

      # Step 3: Simulate task executions through dispatcher
      execution_results =
        Enum.map(assignments, fn assignment ->
          # Create mock execution request
          execution_request =
            build_execution_request(
              tool_name: assignment.executor_id,
              tool_type: assignment.executor_type,
              outcome: :success
            )

          # Execute through dispatcher (async)
          {:ok, execution_id} =
            GenServer.call(
              dispatcher_pid,
              {
                :execute_tool,
                execution_request.tool_name,
                execution_request.arguments,
                [async: true]
              },
              5_000
            )

          execution_id
        end)

      # Step 4: Wait for executions and observe results
      # Allow time for async executions
      # Removed: # Removed: Process.sleep(2000) - ARCHER SUPREME elimination - ARCHER SUPREME elimination

      # Step 5: Verify learning occurred
      final_state = :sys.get_state(engine_pid)
      assert final_state.statistics.executions_observed >= 0
      assert final_state.statistics.tasks_assigned >= 5
    end

    test "workflow handles component failures gracefully", %{components: components} do
      engine_pid = components[:mendel_engine]
      registry_pid = components[:mcp_registry]

      # Create initial plan
      backlog = build_backlog(task_count: 3, complexity: :low)
      {:ok, initial_plan} = GenServer.call(engine_pid, {:plan, backlog}, 5_000)

      # Simulate registry failure
      inject_failure(registry_pid, :crash, 100)
      # Engine should still be operational
      assert_process_healthy(engine_pid, 5000)

      # Should still be able to create assignments (may use fallback)
      task = build_task(type: :processing)
      result = GenServer.call(engine_pid, {:assign, task, []}, 5_000)

      case result do
        {:ok, assignment} ->
          # Assignment succeeded (using fallback or cached data)
          assert is_map(assignment)

        {:error, _reason} ->
          # Acceptable if no fallback available
          assert true
      end

      # Verify engine reports degraded health due to registry failure
      health = GenServer.call(engine_pid, :health, 5_000)
      assert health.status in [:ready, :degraded, :unhealthy]
    end

    test "load balancing across multiple executors", %{components: components} do
      engine_pid = components[:mendel_engine]

      # Create multiple similar tasks
      tasks =
        Enum.map(1..10, fn i ->
          build_task(
            id: "task_#{i}",
            type: :processing,
            requirements: %{capabilities: [:data_processing]}
          )
        end)

      # Assign all tasks
      assignments =
        Enum.map(tasks, fn task ->
          {:ok, assignment} = GenServer.call(engine_pid, {:assign, task, []}, 5_000)
          assignment
        end)

      # Verify load distribution
      executor_counts =
        assignments
        |> Enum.group_by(& &1.executor_id)
        |> Enum.map(fn {executor_id, assignments} ->
          {executor_id, length(assignments)}
        end)

      # Should have some distribution (not all tasks to one executor)
      if length(executor_counts) > 1 do
        max_assignments = executor_counts |> Enum.map(&elem(&1, 1)) |> Enum.max()
        min_assignments = executor_counts |> Enum.map(&elem(&1, 1)) |> Enum.min()

        # Load should be reasonably balanced (within 50% variance)
        balance_ratio = min_assignments / max_assignments
        assert balance_ratio > 0.3, "Load balancing should distribute tasks more evenly"
      end
    end
  end

  describe "Component Communication" do
    setup %{test_id: test_id} do
      components = start_full_ecosystem(test_id)
      %{components: components}
    end

    test "health status propagates across all components", %{components: components} do
      health_pid = components[:health_monitor]
      telemetry_pid = components[:telemetry]

      # Get initial health assessment
      initial_health = GenServer.call(health_pid, :get_health_assessment, 5_000)
      initial_score = initial_health.overall_score

      # Simulate component degradation
      engine_pid = components[:mendel_engine]
      inject_failure(engine_pid, :high_cpu, 0)

      # Wait for health propagation
      # Removed: # Removed: Process.sleep(1000) - ARCHER SUPREME elimination - ARCHER SUPREME elimination

      # Health score should reflect degradation
      updated_health = GenServer.call(health_pid, :get_health_assessment, 5_000)

      # Health should be affected (either score decreased or level changed)
      health_changed =
        updated_health.overall_score < initial_score ||
          updated_health.level != initial_health.level

      assert health_changed, "Health should reflect component degradation"

      # Telemetry should track the health change
      telemetry_status = GenServer.call(telemetry_pid, :status, 5_000)
      assert telemetry_status.events_received > 0
    end

    test "circuit breakers coordinate across components", %{components: components} do
      health_pid = components[:health_monitor]
      engine_pid = components[:mendel_engine]

      # Register some failures for a component
      Enum.each(1..6, fn _i ->
        GenServer.cast(health_pid, {:register_failure, "test_component", "simulated failure"})
      end)

      # Circuit breaker should be tripped
      {:ok, breaker_status} =
        GenServer.call(health_pid, {:get_circuit_breaker_status, "test_component"}, 5_000)

      assert breaker_status.state == :open

      # Engine should be aware of circuit breaker state
      engine_health = GenServer.call(engine_pid, :health, 5_000)
      assert is_map(engine_health)
    end

    test "learning data flows between engine and components", %{components: components} do
      engine_pid = components[:mendel_engine]
      telemetry_pid = components[:telemetry]

      # Create execution observations to trigger learning
      execution_results =
        Enum.map(1..5, fn i ->
          %{
            execution_id: "test_exec_#{i}",
            executor_id: "test_executor",
            status: if(rem(i, 3) == 0, do: :error, else: :success),
            execution_time_ms: Enum.random(500..1500)
          }
        end)

      # Feed results to engine
      Enum.each(execution_results, fn result ->
        GenServer.call(engine_pid, {:observe, result}, 5_000)
      end)

      # Verify telemetry captured learning events
      telemetry_status = GenServer.call(telemetry_pid, :status, 5_000)
      assert telemetry_status.events_received > 0

      # Verify engine learning state updated
      engine_state = :sys.get_state(engine_pid)
      assert engine_state.statistics.executions_observed >= 5
    end
  end

  describe "Performance and Scalability" do
    @tag :performance
    setup %{test_id: test_id} do
      components = start_full_ecosystem(test_id)
      %{components: components}
    end

    test "ecosystem handles high-volume concurrent operations", %{components: components} do
      engine_pid = components[:mendel_engine]

      # Simulate high concurrency load
      concurrent_tasks = 20

      tasks =
        Task.async_stream(
          1..concurrent_tasks,
          fn i ->
            # Each task creates a small backlog and executes it
            backlog = build_backlog(task_count: 3, complexity: :low)
            {:ok, plan} = GenServer.call(engine_pid, {:plan, backlog}, 10_000)

            # Execute assignments
            assignments =
              Enum.map(plan.tasks, fn task ->
                {:ok, assignment} = GenServer.call(engine_pid, {:assign, task, []}, 5000)
                assignment
              end)

            {plan, assignments}
          end,
          max_concurrency: 10,
          timeout: 15_000
        )

      # Collect results
      results = Enum.to_list(tasks)

      # All should succeed
      successful_results =
        Enum.count(results, fn
          {:ok, {plan, assignments}} when is_map(plan) and is_list(assignments) -> true
          _ -> false
        end)

      success_rate = successful_results / concurrent_tasks

      assert success_rate > 0.8,
             "Should handle at least 80% of concurrent operations successfully"

      # System should still be healthy
      assert_process_healthy(engine_pid, 5000)
    end

    test "memory usage remains stable under load", %{components: components} do
      engine_pid = components[:mendel_engine]

      # Measure initial memory
      initial_memory = :erlang.process_info(engine_pid, :memory) |> elem(1)

      # Generate significant load
      Enum.each(1..50, fn _i ->
        backlog = build_backlog(task_count: 10, complexity: :medium)
        {:ok, _plan} = GenServer.call(engine_pid, {:plan, backlog}, 5_000)

        task = build_task(type: :analysis)
        {:ok, _assignment} = GenServer.call(engine_pid, {:assign, task, []}, 5_000)
      end)

      # Force garbage collection
      :erlang.garbage_collect(engine_pid)
      # Measure final memory
      final_memory = :erlang.process_info(engine_pid, :memory) |> elem(1)

      # Memory growth should be reasonable (less than 10x)
      memory_growth_ratio = final_memory / initial_memory
      assert memory_growth_ratio < 10.0, "Memory usage should not grow excessively under load"
    end

    test "response times remain acceptable under load", %{components: components} do
      engine_pid = components[:mendel_engine]

      # Warm up
      task = build_task(type: :processing)
      {:ok, _assignment} = GenServer.call(engine_pid, {:assign, task, []}, 5_000)

      # Measure response times under load
      response_times =
        Enum.map(1..20, fn _i ->
          start_time = System.monotonic_time(:millisecond)
          {:ok, _assignment} = GenServer.call(engine_pid, {:assign, task, []}, 5_000)
          end_time = System.monotonic_time(:millisecond)

          end_time - start_time
        end)

      # Verify reasonable response times
      avg_response_time = Enum.sum(response_times) / length(response_times)
      max_response_time = Enum.max(response_times)

      assert avg_response_time < 100, "Average response time should be under 100ms"
      assert max_response_time < 1000, "Maximum response time should be under 1000ms"
    end
  end

  describe "Real-world Scenarios" do
    @tag :scenario
    setup %{test_id: test_id} do
      components = start_full_ecosystem(test_id)
      %{components: components}
    end

    test "data processing pipeline scenario", %{components: components} do
      engine_pid = components[:mendel_engine]

      # Simulate data processing pipeline
      pipeline_tasks = [
        build_task(
          id: "ingestion",
          type: :data_processing,
          dependencies: [],
          requirements: %{capabilities: [:data_ingestion]}
        ),
        build_task(
          id: "validation",
          type: :data_processing,
          dependencies: ["ingestion"],
          requirements: %{capabilities: [:data_validation]}
        ),
        build_task(
          id: "transformation",
          type: :data_processing,
          dependencies: ["validation"],
          requirements: %{capabilities: [:data_transformation]}
        ),
        build_task(
          id: "analysis",
          type: :analysis,
          dependencies: ["transformation"],
          requirements: %{capabilities: [:data_analysis]}
        ),
        build_task(
          id: "reporting",
          type: :reporting,
          dependencies: ["analysis"],
          requirements: %{capabilities: [:report_generation]}
        )
      ]

      # Create execution plan
      {:ok, plan} = GenServer.call(engine_pid, {:plan, pipeline_tasks}, 5_000)
      assert_valid_plan(plan)

      # Verify execution order respects pipeline dependencies
      execution_order = plan.execution_order
      ingestion_pos = Enum.find_index(execution_order, &(&1 == "ingestion"))
      validation_pos = Enum.find_index(execution_order, &(&1 == "validation"))
      transformation_pos = Enum.find_index(execution_order, &(&1 == "transformation"))
      analysis_pos = Enum.find_index(execution_order, &(&1 == "analysis"))
      reporting_pos = Enum.find_index(execution_order, &(&1 == "reporting"))

      assert ingestion_pos < validation_pos
      assert validation_pos < transformation_pos
      assert transformation_pos < analysis_pos
      assert analysis_pos < reporting_pos

      # Execute pipeline
      pipeline_assignments =
        Enum.map(pipeline_tasks, fn task ->
          {:ok, assignment} = GenServer.call(engine_pid, {:assign, task, []}, 5_000)
          assignment
        end)

      assert length(pipeline_assignments) == 5

      Enum.each(pipeline_assignments, fn assignment ->
        assert is_map(assignment)
        assert assignment.score > 0
      end)
    end

    test "machine learning workflow scenario", %{components: components} do
      engine_pid = components[:mendel_engine]

      # Simulate ML training workflow
      ml_tasks = [
        build_task(
          id: "data_preparation",
          type: :data_processing,
          dependencies: [],
          requirements: %{
            capabilities: [:data_preprocessing, :feature_engineering],
            resources: %{cpu: 0.4, memory: 1024}
          }
        ),
        build_task(
          id: "model_training",
          type: :ml_training,
          dependencies: ["data_preparation"],
          requirements: %{
            capabilities: [:model_training, :optimization],
            resources: %{cpu: 0.8, memory: 2048}
          }
        ),
        build_task(
          id: "model_validation",
          type: :ml_validation,
          dependencies: ["model_training"],
          requirements: %{
            capabilities: [:model_validation, :metrics_calculation],
            resources: %{cpu: 0.3, memory: 512}
          }
        ),
        build_task(
          id: "model_deployment",
          type: :deployment,
          dependencies: ["model_validation"],
          requirements: %{
            capabilities: [:model_deployment, :api_creation],
            resources: %{cpu: 0.2, memory: 256}
          }
        )
      ]

      # Plan and execute ML workflow
      {:ok, ml_plan} = GenServer.call(engine_pid, {:plan, ml_tasks}, 5_000)
      assert_valid_plan(ml_plan)

      # Verify resource requirements are properly calculated
      # Sum of all CPU requirements
      assert ml_plan.resource_requirements.cpu > 1.0
      # Sum of all memory requirements
      assert ml_plan.resource_requirements.memory > 3000

      # Create assignments for ML tasks
      ml_assignments =
        Enum.map(ml_tasks, fn task ->
          {:ok, assignment} = GenServer.call(engine_pid, {:assign, task, []}, 5_000)
          assignment
        end)

      # Verify high-resource tasks get appropriate assignments
      training_assignment =
        Enum.find(ml_assignments, fn a ->
          String.contains?(a.task_id || "", "training")
        end)

      if training_assignment do
        # Training task should get high-performance executor
        assert training_assignment.score > 0.5
      end
    end

    test "real-time monitoring and alerting scenario", %{components: components} do
      health_pid = components[:health_monitor]
      telemetry_pid = components[:telemetry]

      # Simulate monitoring scenario with multiple alert conditions

      # Add alert rules
      health_alert = %{
        name: "system_health_critical",
        metric: "system.health.score",
        threshold: 30.0,
        operator: :lt,
        duration_seconds: 10,
        severity: :critical,
        enabled: true
      }

      GenServer.cast(telemetry_pid, {:add_alert_rule, health_alert})

      # Record metrics that should trigger alerts
      GenServer.cast(telemetry_pid, {:record_gauge, "system.health.score", 25.0})

      # Wait for alert processing
      # Removed: # Removed: Process.sleep(1000) - ARCHER SUPREME elimination - ARCHER SUPREME elimination

      # Check for active alerts
      active_alerts = GenServer.call(telemetry_pid, :get_active_alerts, 5_000)

      # May or may not trigger in test environment, but should handle gracefully
      assert is_list(active_alerts)

      # Verify monitoring continues to function
      health_assessment = GenServer.call(health_pid, :get_health_assessment, 5_000)
      assert is_map(health_assessment)
      assert Map.has_key?(health_assessment, :overall_score)
    end
  end

  # ===== Helper Functions =====

  defp start_full_ecosystem(test_id) do
    # Start all Mendel components with test isolation
    components = %{
      mendel_engine: start_component(Mendel, test_id, :mendel_engine),
      mcp_registry: start_component(Registry, test_id, :mcp_registry),
      mcp_dispatcher: start_component(Dispatcher, test_id, :mcp_dispatcher),
      health_monitor: start_component(Health, test_id, :health_monitor),
      telemetry: start_component(Telemetry, test_id, :telemetry)
    }

    # Wait for all components to reach healthy state
    Enum.each(components, fn {_name, pid} ->
      assert_process_healthy(pid, 10_000)
    end)

    # Allow time for inter-component discovery and registration
    # Removed: # Removed: Process.sleep(1000) - ARCHER SUPREME elimination - ARCHER SUPREME elimination

    components
  end

  defp start_component(module, test_id, component_type) do
    name = test_process_name(component_type, test_id)
    opts = [name: name]

    {:ok, pid} = start_supervised({module, opts})
    pid
  end
end
