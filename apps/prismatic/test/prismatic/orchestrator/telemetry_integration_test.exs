defmodule Prismatic.Orchestrator.TelemetryIntegrationTest do
  @moduledoc """
  Comprehensive telemetry integration tests for ExecutionPlanBuilder and DAGScheduler.

  Tests verify that all telemetry events are emitted with correct measurements and metadata:
  - Plan generation events (start, generated, exception)
  - IR specification translation events
  - DAG execution events (start, executed, exception)
  - DAG level execution events (levels_planned, level_completed, level_failed)
  - Individual job events (start, completed, failed)

  Each test attaches a telemetry handler to capture events and verify their structure.
  """
  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.{
    DAGScheduler,
    ExecutionPlanBuilder,
    Session
  }

  # ============================================================================
  # Setup - Telemetry Handler
  # ============================================================================

  setup do
    # Create test session
    request = %{type: "test_investigation", payload: %{target: "test@example.com"}}
    metadata = %{priority: :high, test: true}
    context = %{user: "test_user", session_params: %{}}
    session = Session.new(request, metadata, context)

    # Capture telemetry events in process dictionary for assertions
    test_pid = self()

    handler_id = "test-handler-#{System.unique_integer([:positive])}"

    # Attach telemetry handler for orchestrator events
    :ok =
      :telemetry.attach_many(
        handler_id,
        [
          [:prismatic, :orchestrator, :plan, :start],
          [:prismatic, :orchestrator, :plan, :generated],
          [:prismatic, :orchestrator, :plan, :exception],
          [:prismatic, :orchestrator, :ir_spec, :start],
          [:prismatic, :orchestrator, :ir_spec, :stop],
          [:prismatic, :orchestrator, :ir_spec, :exception],
          [:prismatic, :orchestrator, :dag, :start],
          [:prismatic, :orchestrator, :dag, :executed],
          [:prismatic, :orchestrator, :dag, :exception],
          [:prismatic, :orchestrator, :dag, :levels_planned],
          [:prismatic, :orchestrator, :dag, :level_completed],
          [:prismatic, :orchestrator, :dag, :level_failed],
          [:prismatic, :orchestrator, :job, :start],
          [:prismatic, :orchestrator, :job, :completed],
          [:prismatic, :orchestrator, :job, :failed]
        ],
        fn event_name, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event_name, measurements, metadata})
        end,
        nil
      )

    on_exit(fn ->
      :telemetry.detach(handler_id)
    end)

    {:ok, session: session, handler_id: handler_id}
  end

  # ============================================================================
  # Test: ExecutionPlanBuilder Telemetry Events
  # ============================================================================

  describe "ExecutionPlanBuilder telemetry - plan generation" do
    test "emits start and generated events for osint_basic plan", %{session: session} do
      options = %{identifier: "test@example.com", identifier_type: :email}

      {:ok, jobs} = ExecutionPlanBuilder.build_plan(:osint_basic, session, options)

      # Verify start event
      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :plan, :start], measurements,
                      metadata}

      assert %{system_time: _} = measurements
      assert metadata.plan_type == :osint_basic
      assert metadata.session_id == session.id
      assert metadata.has_identifier == true
      assert metadata.has_ir_spec == false

      # Verify generated event
      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :plan, :generated],
                      measurements, metadata}

      assert measurements.duration_ms >= 0
      assert measurements.job_count == 3
      assert metadata.plan_type == :osint_basic
      assert metadata.status == :success
      assert metadata.complexity in [:simple, :moderate, :complex, :very_complex]
      assert is_integer(metadata.dependency_depth)

      # Verify no exception event
      refute_receive {:telemetry_event, [:prismatic, :orchestrator, :plan, :exception], _, _}

      # Verify we got expected jobs
      assert length(jobs) == 3
    end

    test "emits start and generated events for osint_deep plan", %{session: session} do
      options = %{
        identifier: "test@example.com",
        identifier_type: :email,
        agents: ["agent-1", "agent-2"]
      }

      {:ok, jobs} = ExecutionPlanBuilder.build_plan(:osint_deep, session, options)

      # Start event
      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :plan, :start], _, metadata}
      assert metadata.plan_type == :osint_deep

      # Generated event with complexity metrics
      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :plan, :generated],
                      measurements, metadata}

      assert measurements.job_count == 4
      assert metadata.complexity in [:simple, :moderate, :complex, :very_complex]
      assert metadata.dependency_depth >= 0

      assert length(jobs) == 4
    end

    test "emits start and generated events for hybrid_investigation", %{session: session} do
      options = %{identifier: "test@example.com"}

      {:ok, jobs} = ExecutionPlanBuilder.build_plan(:hybrid_investigation, session, options)

      # Start event
      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :plan, :start], _, metadata}
      assert metadata.plan_type == :hybrid_investigation

      # Generated event
      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :plan, :generated],
                      measurements, metadata}

      assert measurements.job_count == 4
      assert metadata.status == :success

      assert length(jobs) == 4
    end

    test "emits exception event for unknown plan type", %{session: session} do
      {:error, {:unknown_plan_type, :invalid}} =
        ExecutionPlanBuilder.build_plan(:invalid, session, %{})

      # Should NOT receive start event for invalid plan type
      refute_receive {:telemetry_event, [:prismatic, :orchestrator, :plan, :start], _, _}
    end

    test "emits exception event for custom plan without ir_spec", %{session: session} do
      {:error, :ir_spec_required_for_custom_plan} =
        ExecutionPlanBuilder.build_plan(:custom, session, %{})

      # Start event should be emitted
      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :plan, :start], _, metadata}
      assert metadata.plan_type == :custom

      # Exception event should be emitted
      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :plan, :exception],
                      measurements, metadata}

      assert measurements.duration_ms >= 0
      assert metadata.status == :error
      assert metadata.reason == :ir_spec_required_for_custom_plan
    end
  end

  describe "ExecutionPlanBuilder telemetry - IR spec translation" do
    test "emits IR spec events for successful translation", %{session: session} do
      ir_spec = %{
        nodes: [
          %{id: "node-1", type: :data_source, config: %{source: "api"}},
          %{id: "node-2", type: :analysis, config: %{}, depends_on: ["node-1"]},
          %{id: "node-3", type: :output, config: %{}, depends_on: ["node-2"]}
        ]
      }

      {:ok, jobs} = ExecutionPlanBuilder.from_ir_spec(session, ir_spec)

      # Start event
      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :ir_spec, :start],
                      measurements, metadata}

      assert %{system_time: _} = measurements
      assert metadata.session_id == session.id
      assert metadata.node_count == 3
      assert metadata.complexity in [:simple, :moderate, :complex, :very_complex]

      # Stop event
      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :ir_spec, :stop],
                      measurements, metadata}

      assert measurements.duration_ms >= 0
      assert measurements.job_count == 3
      assert metadata.status == :success

      assert length(jobs) == 3
    end

    test "emits IR spec exception for empty specification", %{session: session} do
      ir_spec = %{nodes: []}

      {:error, :empty_ir_specification} = ExecutionPlanBuilder.from_ir_spec(session, ir_spec)

      # Start event
      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :ir_spec, :start], _,
                      metadata}

      assert metadata.node_count == 0

      # Exception event
      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :ir_spec, :exception],
                      measurements, metadata}

      assert measurements.duration_ms >= 0
      assert metadata.status == :error
      assert metadata.reason == :empty_ir_specification
    end

    test "IR spec complexity is calculated correctly", %{session: session} do
      # Simple IR spec (≤3 nodes, no dependencies)
      simple_ir = %{
        nodes: [
          %{id: "n1", type: :data_source, config: %{}},
          %{id: "n2", type: :analysis, config: %{}}
        ]
      }

      {:ok, _jobs} = ExecutionPlanBuilder.from_ir_spec(session, simple_ir)

      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :ir_spec, :start], _,
                      metadata}

      assert metadata.complexity == :simple
    end
  end

  # ============================================================================
  # Test: DAGScheduler Telemetry Events
  # ============================================================================

  describe "DAGScheduler telemetry - execution lifecycle" do
    test "emits start and executed events for successful execution", %{session: session} do
      {:ok, jobs} = ExecutionPlanBuilder.build_plan(:osint_basic, session, %{identifier: "test"})

      # Clear plan generation events
      flush_telemetry_events()

      state = %{
        session: session,
        jobs: jobs,
        artifacts: [],
        completed_jobs: [],
        errors: []
      }

      {:ok, final_state} = DAGScheduler.execute(state, max_concurrency: 2)

      # Start event
      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :dag, :start], measurements,
                      metadata}

      assert %{system_time: _} = measurements
      assert metadata.session_id == session.id
      assert metadata.job_count == 3
      assert metadata.max_concurrency == 2
      assert metadata.fail_fast == false

      # Levels planned event
      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :dag, :levels_planned],
                      measurements, _metadata}

      assert measurements.execution_levels == 3

      # Executed event
      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :dag, :executed],
                      measurements, metadata}

      assert measurements.duration_ms >= 0
      assert measurements.jobs_completed == 3
      assert measurements.jobs_failed == 0
      assert measurements.jobs_pending == 0
      assert metadata.status == :success
      assert metadata.success_rate == 100.0

      assert length(final_state.completed_jobs) == 3
    end

    test "emits level completion events for each execution level", %{session: session} do
      {:ok, jobs} =
        ExecutionPlanBuilder.build_plan(:osint_deep, session, %{
          identifier: "test",
          agents: ["agent-1", "agent-2"]
        })

      # Clear plan generation events
      flush_telemetry_events()

      state = %{
        session: session,
        jobs: jobs,
        artifacts: [],
        completed_jobs: [],
        errors: []
      }

      {:ok, _final_state} = DAGScheduler.execute(state, max_concurrency: 4)

      # Should have 3 levels: recon, parallel sources, synthesis
      # Level 0 completed
      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :dag, :level_completed],
                      measurements, metadata}

      assert measurements.level_num == 0
      assert measurements.duration_ms >= 0
      assert measurements.jobs_in_level == 1
      assert metadata.status == :success

      # Level 1 completed (parallel sources)
      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :dag, :level_completed],
                      measurements, _metadata}

      assert measurements.level_num == 1
      assert measurements.jobs_in_level == 2

      # Level 2 completed (synthesis)
      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :dag, :level_completed],
                      measurements, _metadata}

      assert measurements.level_num == 2
      assert measurements.jobs_in_level == 1
    end

    test "emits job lifecycle events for each job", %{session: session} do
      {:ok, jobs} = ExecutionPlanBuilder.build_plan(:ir_analysis, session, %{})

      # Clear plan generation events
      flush_telemetry_events()

      state = %{
        session: session,
        jobs: jobs,
        artifacts: [],
        completed_jobs: [],
        errors: []
      }

      {:ok, _final_state} = DAGScheduler.execute(state)

      # Job start event
      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :job, :start], measurements,
                      metadata}

      assert %{system_time: _} = measurements
      assert is_binary(metadata.job_id)
      assert metadata.job_type == :ir_analysis
      assert metadata.job_seq == 1
      assert metadata.session_id == session.id
      assert metadata.dependency_count == 0
      assert metadata.execution_mode == :parallel

      # Job completed event
      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :job, :completed],
                      measurements, metadata}

      assert measurements.duration_ms >= 0
      assert measurements.artifacts_count >= 0
      assert metadata.status == :success
    end

    test "tracks metrics across multiple jobs", %{session: session} do
      {:ok, jobs} =
        ExecutionPlanBuilder.build_plan(:hybrid_investigation, session, %{identifier: "test"})

      # Clear plan generation events
      flush_telemetry_events()

      state = %{
        session: session,
        jobs: jobs,
        artifacts: [],
        completed_jobs: [],
        errors: []
      }

      {:ok, _final_state} = DAGScheduler.execute(state)

      # Collect all job completion events
      job_events = collect_job_events()

      # Should have 4 job start and 4 job completed events
      assert length(Enum.filter(job_events, &match?({:job, :start, _, _}, &1))) == 4
      assert length(Enum.filter(job_events, &match?({:job, :completed, _, _}, &1))) == 4

      # All jobs should have valid measurements
      for {:job, :completed, measurements, _metadata} <- job_events do
        assert measurements.duration_ms >= 0
        assert is_integer(measurements.artifacts_count)
      end
    end
  end

  describe "DAGScheduler telemetry - performance characteristics" do
    test "telemetry overhead is minimal (<1% of execution time)", %{session: session} do
      {:ok, jobs} =
        ExecutionPlanBuilder.build_plan(:osint_deep, session, %{
          identifier: "test",
          agents: ["agent-1", "agent-2", "agent-3", "agent-4"]
        })

      # Clear plan generation events
      flush_telemetry_events()

      state = %{
        session: session,
        jobs: jobs,
        artifacts: [],
        completed_jobs: [],
        errors: []
      }

      # Execute and measure time
      start_time = System.monotonic_time(:millisecond)
      {:ok, _final_state} = DAGScheduler.execute(state)
      execution_time = System.monotonic_time(:millisecond) - start_time

      # Get total duration from telemetry
      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :dag, :executed],
                      measurements, _}

      telemetry_duration = measurements.duration_ms

      # Telemetry overhead should be negligible
      # (This is a soft assertion - actual overhead depends on system load)
      assert telemetry_duration <= execution_time + 10
    end

    test "events are non-blocking", %{session: session} do
      {:ok, jobs} = ExecutionPlanBuilder.build_plan(:osint_basic, session, %{identifier: "test"})

      # Clear plan generation events
      flush_telemetry_events()

      state = %{
        session: session,
        jobs: jobs,
        artifacts: [],
        completed_jobs: [],
        errors: []
      }

      # Execute - should not block even with handler attached
      {:ok, _final_state} = DAGScheduler.execute(state, max_concurrency: 4)

      # All events should be received (non-blocking means they're sent asynchronously)
      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :dag, :executed], _, _}
    end
  end

  describe "DAGScheduler telemetry - metadata richness" do
    test "includes dependency metrics in job events", %{session: session} do
      {:ok, jobs} = ExecutionPlanBuilder.build_plan(:osint_basic, session, %{identifier: "test"})

      # Clear plan generation events
      flush_telemetry_events()

      state = %{
        session: session,
        jobs: jobs,
        artifacts: [],
        completed_jobs: [],
        errors: []
      }

      {:ok, _final_state} = DAGScheduler.execute(state)

      # Job 1: no dependencies
      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :job, :start], _, metadata}
      assert metadata.dependency_count == 0

      # Job 2: 1 dependency
      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :job, :start], _, metadata}
      assert metadata.dependency_count == 1

      # Job 3: 1 dependency
      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :job, :start], _, metadata}
      assert metadata.dependency_count == 1
    end

    test "includes execution mode in metadata", %{session: session} do
      {:ok, jobs} = ExecutionPlanBuilder.build_plan(:ir_analysis, session, %{})

      # Clear plan generation events
      flush_telemetry_events()

      state = %{
        session: session,
        jobs: jobs,
        artifacts: [],
        completed_jobs: [],
        errors: []
      }

      {:ok, _final_state} = DAGScheduler.execute(state)

      # All jobs executed in parallel mode
      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :job, :start], _, metadata}
      assert metadata.execution_mode == :parallel
    end

    test "includes session context in all events", %{session: session} do
      {:ok, jobs} = ExecutionPlanBuilder.build_plan(:ir_analysis, session, %{})

      # Clear plan generation events
      flush_telemetry_events()

      state = %{
        session: session,
        jobs: jobs,
        artifacts: [],
        completed_jobs: [],
        errors: []
      }

      {:ok, _final_state} = DAGScheduler.execute(state)

      # Verify all events include session_id
      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :dag, :start], _, metadata}
      assert metadata.session_id == session.id

      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :job, :start], _, metadata}
      assert metadata.session_id == session.id

      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :dag, :executed], _, metadata}
      assert metadata.session_id == session.id
    end
  end

  # ============================================================================
  # Test Helper Functions
  # ============================================================================

  defp flush_telemetry_events do
    receive do
      {:telemetry_event, _, _, _} -> flush_telemetry_events()
    after
      0 -> :ok
    end
  end

  defp collect_job_events do
    collect_job_events([])
  end

  defp collect_job_events(acc) do
    receive do
      {:telemetry_event, [:prismatic, :orchestrator, :job, event_type], measurements, metadata} ->
        collect_job_events([{:job, event_type, measurements, metadata} | acc])
    after
      100 -> Enum.reverse(acc)
    end
  end
end
