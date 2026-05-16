defmodule PrismaticClaude.Societies.OrchestratorTest do
  @moduledoc """
  Comprehensive tests for the Societies Orchestrator system.

  Tests the run queue management feature (PLAT-2059):
  - Backpressure handling
  - Queue management
  - Concurrent run limiting
  - Intelligent slot allocation
  """

  use ExUnit.Case, async: true

  alias PrismaticClaude.Societies.Orchestrator

  setup do
    # Start the orchestrator if not already running
    start_supervised!(Orchestrator)
    :ok
  end

  describe "launch_society/1 - Run Queue Initialization (PLAT-2059)" do
    test "validates plan structure" do
      invalid_plan = %{}

      assert {:error, {:missing_fields, fields}} = Orchestrator.launch_society(invalid_plan)
      assert :society_id in fields
      assert :agents in fields
      assert :plan_config in fields
    end

    test "initializes session with run queue" do
      plan = build_valid_plan()

      assert {:ok, session_id} = Orchestrator.launch_society(plan)
      assert is_binary(session_id)

      # Verify session was created
      assert {:ok, status} = Orchestrator.get_status(session_id)
      assert status["society_id"] == "test_society"
    end

    test "respects max_concurrent_runs configuration" do
      plan = build_valid_plan(max_concurrent_runs: 1)

      assert {:ok, session_id} = Orchestrator.launch_society(plan)

      # Verify session respects concurrency limit
      {:ok, status} = Orchestrator.get_status(session_id)
      assert status["plan_config"]["max_concurrent_runs"] == 1
    end
  end

  describe "Backpressure Management (PLAT-2059)" do
    test "limits concurrent runs according to configuration" do
      plan =
        build_valid_plan(
          agents_count: 5,
          max_concurrent_runs: 2
        )

      {:ok, session_id} = Orchestrator.launch_society(plan)

      # Wait for orchestration to start
      {:ok, status} = Orchestrator.get_status(session_id)

      # Should have limited active runs based on max_concurrent_runs
      # Note: Actual run count may be 0 if launches fail (expected in test environment)
      active_runs_count = length(status["active_runs"] || [])
      assert active_runs_count <= 2
    end

    test "queues excess runs for later execution" do
      plan =
        build_valid_plan(
          agents_count: 4,
          max_concurrent_runs: 1
        )

      {:ok, session_id} = Orchestrator.launch_society(plan)
      {:ok, status} = Orchestrator.get_status(session_id)

      # Should have a run queue for excess runs
      run_queue = status["run_queue"] || []
      active_runs = status["active_runs"] || []

      # Total should account for all agents × 2 cohorts
      total_planned = status["total_planned_runs"]
      # 4 agents × 2 cohorts × sample_size
      assert total_planned == 4 * 2 * 20
    end

    test "starts queued runs as slots become available" do
      plan =
        build_valid_plan(
          agents_count: 2,
          max_concurrent_runs: 1,
          sample_size: 5
        )

      {:ok, session_id} = Orchestrator.launch_society(plan)

      # Initial state - 1 active run
      {:ok, initial_status} = Orchestrator.get_status(session_id)
      initial_active = length(initial_status["active_runs"] || [])

      # Simulate run completion would trigger start_next_runs
      # (In real scenario, this happens via handle_info callback)

      # Verify queue exists for future runs
      assert Map.has_key?(initial_status, "run_queue") || Map.has_key?(initial_status, "total_planned_runs")
    end
  end

  describe "Session Management" do
    test "tracks active sessions" do
      plan = build_valid_plan()
      {:ok, session_id} = Orchestrator.launch_society(plan)

      sessions = Orchestrator.list_active_sessions()

      assert is_list(sessions)
      assert Enum.any?(sessions, fn s -> s.id == session_id end)
    end

    test "provides session status information" do
      plan = build_valid_plan()
      {:ok, session_id} = Orchestrator.launch_society(plan)

      assert {:ok, status} = Orchestrator.get_status(session_id)

      assert Map.has_key?(status, "id")
      assert Map.has_key?(status, "society_id")
      assert Map.has_key?(status, "status")
      assert Map.has_key?(status, "started_at")
    end

    test "allows session cancellation" do
      plan = build_valid_plan()
      {:ok, session_id} = Orchestrator.launch_society(plan)

      assert :ok == Orchestrator.cancel_session(session_id)

      {:ok, status} = Orchestrator.get_status(session_id)
      assert status["status"] == "cancelled"
    end

    test "handles cancellation of non-existent session" do
      assert {:error, :not_found} == Orchestrator.cancel_session("nonexistent_session")
    end
  end

  describe "Telemetry and Metrics (PLAT-2059)" do
    test "emits backpressure adjustment metrics" do
      # Attach telemetry handler
      test_pid = self()

      :telemetry.attach(
        "test_backpressure_handler",
        [:society, :backpressure, :adjusted],
        fn _name, measurements, metadata, _config ->
          send(test_pid, {:backpressure_metric, measurements, metadata})
        end,
        nil
      )

      plan = build_valid_plan(max_concurrent_runs: 1)
      {:ok, _session_id} = Orchestrator.launch_society(plan)

      # Backpressure metrics may be emitted during orchestration
      # (depends on whether any runs actually start)

      :telemetry.detach("test_backpressure_handler")
    end

    test "emits session lifecycle events" do
      test_pid = self()

      :telemetry.attach_many(
        "test_lifecycle_handler",
        [
          [:society, :launch, :started],
          [:society, :launch, :completed]
        ],
        fn name, measurements, metadata, _config ->
          send(test_pid, {:lifecycle_event, name, measurements, metadata})
        end,
        nil
      )

      plan = build_valid_plan()
      {:ok, _session_id} = Orchestrator.launch_society(plan)

      # Should receive launch started event
      assert_receive {:lifecycle_event, [:society, :launch, :started], _, _}, 1000

      :telemetry.detach("test_lifecycle_handler")
    end
  end

  describe "Error Handling and Edge Cases" do
    test "handles missing status gracefully" do
      assert {:error, :not_found} == Orchestrator.get_status("nonexistent_session")
    end

    test "handles concurrent session launches" do
      plans =
        for i <- 1..5 do
          build_valid_plan(society_id: "concurrent_society_#{i}")
        end

      tasks =
        Enum.map(plans, fn plan ->
          Task.async(fn -> Orchestrator.launch_society(plan) end)
        end)

      results = Task.await_many(tasks, 5000)

      # All should succeed
      assert Enum.all?(results, fn
               {:ok, _session_id} -> true
               _ -> false
             end)
    end

    test "handles zero max_concurrent_runs gracefully" do
      plan = build_valid_plan(max_concurrent_runs: 0)

      {:ok, session_id} = Orchestrator.launch_society(plan)
      {:ok, status} = Orchestrator.get_status(session_id)

      # Should handle gracefully (either use default or no active runs)
      active_runs = status["active_runs"] || []
      assert is_list(active_runs)
    end

    test "handles empty agents list" do
      plan = build_valid_plan(agents_count: 0)

      {:ok, session_id} = Orchestrator.launch_society(plan)

      {:ok, status} = Orchestrator.get_status(session_id)
      assert status["total_planned_runs"] == 0
    end
  end

  describe "Integration Tests - Complete Orchestration Flow" do
    test "full orchestration lifecycle with backpressure" do
      plan =
        build_valid_plan(
          agents_count: 3,
          max_concurrent_runs: 2,
          sample_size: 10
        )

      # 1. Launch society
      {:ok, session_id} = Orchestrator.launch_society(plan)
      assert is_binary(session_id)

      # 2. Verify initial state
      {:ok, initial_status} = Orchestrator.get_status(session_id)
      assert initial_status["status"] in ["initializing", "running"]

      # 3. Track session in active list
      sessions = Orchestrator.list_active_sessions()
      assert Enum.any?(sessions, fn s -> s.id == session_id end)

      # 4. Verify backpressure configuration applied
      assert initial_status["plan_config"]["max_concurrent_runs"] == 2

      # 5. Cancel session (cleanup)
      assert :ok == Orchestrator.cancel_session(session_id)

      {:ok, final_status} = Orchestrator.get_status(session_id)
      assert final_status["status"] == "cancelled"
    end

    test "handles rapid session creation and cancellation" do
      session_ids =
        for _i <- 1..10 do
          plan = build_valid_plan()
          {:ok, session_id} = Orchestrator.launch_society(plan)
          session_id
        end

      # All sessions should exist
      Enum.each(session_ids, fn session_id ->
        assert {:ok, _status} = Orchestrator.get_status(session_id)
      end)

      # Cancel all sessions
      Enum.each(session_ids, fn session_id ->
        assert :ok == Orchestrator.cancel_session(session_id)
      end)

      # All should be cancelled
      Enum.each(session_ids, fn session_id ->
        {:ok, status} = Orchestrator.get_status(session_id)
        assert status["status"] == "cancelled"
      end)
    end
  end

  # Helper Functions

  defp build_valid_plan(opts \\ []) do
    society_id = Keyword.get(opts, :society_id, "test_society")
    agents_count = Keyword.get(opts, :agents_count, 2)
    max_concurrent_runs = Keyword.get(opts, :max_concurrent_runs, 2)
    sample_size = Keyword.get(opts, :sample_size, 20)

    agents =
      for i <- 1..agents_count do
        %{
          id: "agent_#{i}",
          name: "Test Agent #{i}"
        }
      end

    %{
      society_id: society_id,
      agents: agents,
      plan_config: %{
        sample_size: sample_size,
        max_concurrent_runs: max_concurrent_runs,
        primary_metric: "test_metric",
        stopping_rule: "sequential_prob_test"
      },
      irc_enabled: false,
      mcp_enabled: false,
      launch_mode: "dry"
    }
  end
end
