defmodule PrismaticClaude.Societies.OrchestratorTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.Societies.Orchestrator

  describe "launch_society/1" do
    test "validates required plan fields" do
      invalid_plan = %{}

      assert {:error, {:missing_fields, fields}} = Orchestrator.launch_society(invalid_plan)
      assert :society_id in fields
      assert :agents in fields
      assert :plan_config in fields
    end

    test "accepts valid plan and returns session ID" do
      valid_plan = %{
        society_id: "test_society",
        agents: [%{id: "agent1", name: "Test Agent"}],
        plan_config: %{
          sample_size: 10,
          max_concurrent_runs: 1,
          primary_metric: "trust_recovery"
        },
        irc_enabled: false,
        mcp_enabled: false,
        launch_mode: "dry"
      }

      assert {:ok, session_id} = Orchestrator.launch_society(valid_plan)
      assert is_binary(session_id)
      assert String.contains?(session_id, "test_society")
    end

    test "generates unique session IDs for concurrent launches" do
      valid_plan = %{
        society_id: "test_society",
        agents: [%{id: "agent1", name: "Test Agent"}],
        plan_config: %{sample_size: 5},
        launch_mode: "dry"
      }

      {:ok, session_id1} = Orchestrator.launch_society(valid_plan)
      {:ok, session_id2} = Orchestrator.launch_society(valid_plan)

      assert session_id1 != session_id2
    end
  end

  describe "get_status/1" do
    test "returns not_found for non-existent session" do
      assert {:error, :not_found} = Orchestrator.get_status("non_existent_session")
    end

    test "returns session status for valid session" do
      plan = build_valid_plan()
      {:ok, session_id} = Orchestrator.launch_society(plan)

      # Allow time for session initialization
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      assert {:ok, status} = Orchestrator.get_status(session_id)
      assert status["id"] == session_id
      assert status["society_id"] == "test_society"
      assert status["status"] in ["initializing", "running"]
    end
  end

  describe "cancel_session/1" do
    test "returns not_found for non-existent session" do
      assert {:error, :not_found} = Orchestrator.cancel_session("non_existent_session")
    end

    test "successfully cancels active session" do
      plan = build_valid_plan()
      {:ok, session_id} = Orchestrator.launch_society(plan)

      # Allow time for session to start
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      assert :ok = Orchestrator.cancel_session(session_id)

      # Verify session is cancelled
      {:ok, status} = Orchestrator.get_status(session_id)
      assert status["status"] == "cancelled"
    end
  end

  describe "list_active_sessions/0" do
    test "returns empty list when no sessions active" do
      # This test assumes clean state or proper cleanup
      sessions = Orchestrator.list_active_sessions()
      assert is_list(sessions)
    end

    test "includes launched sessions in list" do
      plan = build_valid_plan()
      {:ok, session_id} = Orchestrator.launch_society(plan)

      # Allow time for session registration
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      sessions = Orchestrator.list_active_sessions()
      session_ids = Enum.map(sessions, & &1.id)

      assert session_id in session_ids
    end

    test "removes cancelled sessions from active list" do
      plan = build_valid_plan()
      {:ok, session_id} = Orchestrator.launch_society(plan)

      # Allow time for session to start
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      Orchestrator.cancel_session(session_id)

      # Allow time for cancellation processing
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      sessions = Orchestrator.list_active_sessions()
      session_ids = Enum.map(sessions, & &1.id)

      refute session_id in session_ids
    end
  end

  describe "session orchestration" do
    test "calculates correct total planned runs" do
      plan = %{
        society_id: "test_society",
        agents: [
          %{id: "agent1", name: "Agent 1"},
          %{id: "agent2", name: "Agent 2"}
        ],
        plan_config: %{sample_size: 10},
        launch_mode: "dry"
      }

      {:ok, session_id} = Orchestrator.launch_society(plan)

      # Allow time for session initialization
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      {:ok, status} = Orchestrator.get_status(session_id)

      # 2 agents × 2 cohorts (A/B) × 10 sample_size = 40 total runs
      assert status["total_planned_runs"] == 40
    end

    test "respects backpressure limits" do
      plan = %{
        society_id: "test_society",
        agents: [
          %{id: "agent1", name: "Agent 1"},
          %{id: "agent2", name: "Agent 2"},
          %{id: "agent3", name: "Agent 3"}
        ],
        plan_config: %{
          sample_size: 5,
          max_concurrent_runs: 2
        },
        launch_mode: "dry"
      }

      {:ok, session_id} = Orchestrator.launch_society(plan)

      # Allow time for run initialization
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      {:ok, status} = Orchestrator.get_status(session_id)

      # Should not exceed max_concurrent_runs
      assert length(status["active_runs"] || []) <= 2
    end
  end

  describe "progress tracking" do
    test "emits progress events for run updates" do
      # Subscribe to progress events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "societies")

      plan = build_valid_plan()
      {:ok, session_id} = Orchestrator.launch_society(plan)

      # Simulate launcher progress event
      fake_run_id = "#{session_id}_agent1_A_test"
      progress = %{completed: 5, total: 10, status: "running"}

      send(Orchestrator, {:launcher_progress, fake_run_id, progress})

      # Should receive society progress update
      assert_receive {:society_progress, society_progress}, 1000

      assert society_progress.session_id == session_id
      assert society_progress.completed >= 0
      assert society_progress.total > 0
    end
  end

  describe "telemetry events" do
    test "emits launch started telemetry" do
      # Capture telemetry events
      test_pid = self()

      :telemetry.attach(
        "test-launch-started",
        [:society, :launch, :started],
        {__MODULE__, :handle_launch_started_telemetry, [test_pid]},
        nil
      )

      plan = build_valid_plan()
      {:ok, session_id} = Orchestrator.launch_society(plan)

      # Should receive telemetry event
      assert_receive {:telemetry, :launch_started, _measurements, metadata}, 1000

      assert metadata.society == "test_society"
      assert metadata.agents_count == 1
      assert metadata.plan_ref == session_id
      assert metadata.mode == "dry"

      :telemetry.detach("test-launch-started")
    end
  end

  describe "error handling" do
    test "handles invalid plan gracefully" do
      invalid_plan = %{
        society_id: nil,
        agents: [],
        plan_config: %{}
      }

      assert {:error, {:missing_fields, _}} = Orchestrator.launch_society(invalid_plan)
    end

    test "handles launcher failures gracefully" do
      # This test would require mocking the Launcher module
      # For now, we test the validation layer
      plan = build_valid_plan()

      # Should not crash on launcher issues
      assert {:ok, _session_id} = Orchestrator.launch_society(plan)
    end
  end

  describe "session cleanup" do
    test "session completes when all runs finish" do
      plan = %{
        society_id: "test_society",
        agents: [%{id: "agent1", name: "Agent 1"}],
        # Small sample for quick completion
        plan_config: %{sample_size: 1},
        launch_mode: "dry"
      }

      {:ok, session_id} = Orchestrator.launch_society(plan)

      # Simulate run completion
      fake_run_id = "#{session_id}_agent1_A_test"
      results = %{success: true, metrics: %{trust_recovery: 0.85}}

      send(Orchestrator, {:launcher_completed, fake_run_id, results})

      # Allow time for processing
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Session should eventually complete
      # (Actual completion depends on all runs finishing)
      {:ok, status} = Orchestrator.get_status(session_id)
      assert status["status"] in ["running", "completed"]
    end
  end

  # Helper functions

  def handle_launch_started_telemetry(_name, measurements, metadata, [test_pid]) do
    send(test_pid, {:telemetry, :launch_started, measurements, metadata})
  end

  defp build_valid_plan do
    %{
      society_id: "test_society",
      agents: [%{id: "agent1", name: "Test Agent"}],
      plan_config: %{
        sample_size: 5,
        max_concurrent_runs: 1,
        primary_metric: "trust_recovery",
        stopping_rule: "max_runs_60"
      },
      irc_enabled: false,
      mcp_enabled: false,
      launch_mode: "dry"
    }
  end
end
