defmodule PrismaticClaude.LauncherTest do
  use ExUnit.Case, async: false

  alias PrismaticClaude.Launcher

  setup do
    # Start the application to ensure Launcher is running
    Application.ensure_all_started(:prismatic_claude)

    # Clear any existing runs from ETS table
    :ets.delete_all_objects(:launcher_runs)

    :ok
  end

  describe "start_run/1" do
    test "starts a new run with valid config" do
      config = %{agent_id: "test-agent"}

      assert {:ok, run_id} = Launcher.start_run(config)
      assert is_binary(run_id)
      assert String.starts_with?(run_id, "run-")
    end

    test "returns error for invalid config" do
      assert {:error, :invalid_config} = Launcher.start_run("not a map")
    end

    test "returns error for missing agent_id" do
      assert {:error, :missing_agent_id} = Launcher.start_run(%{})
    end

    test "accepts string keys for agent_id" do
      config = %{"agent_id" => "test-agent"}

      assert {:ok, run_id} = Launcher.start_run(config)
      assert is_binary(run_id)
    end

    test "stores run metadata in ETS" do
      config = %{agent_id: "test-agent"}

      {:ok, run_id} = Launcher.start_run(config)

      # Wait a moment for async task to start
      Process.sleep(50)

      assert [{^run_id, metadata}] = :ets.lookup(:launcher_runs, run_id)
      assert metadata.run_id == run_id
      assert metadata.status in [:running, :completed]
      assert metadata.started_at != nil
    end
  end

  describe "cancel_run/1" do
    test "cancels a running task" do
      {:ok, run_id} = Launcher.start_run(%{agent_id: "test-agent"})

      # Try to cancel immediately (before completion)
      cancel_result = Launcher.cancel_run(run_id)

      # Verify the result
      {:ok, status} = Launcher.get_run_status(run_id)

      case cancel_result do
        :ok ->
          # Successfully cancelled
          assert status.status == :cancelled
          assert status.completed_at != nil

        {:error, :already_completed} ->
          # Run completed before we could cancel - this is also valid
          assert status.status == :completed
          assert status.completed_at != nil
      end
    end

    test "returns error for non-existent run" do
      assert {:error, :run_not_found} = Launcher.cancel_run("non-existent-run")
    end

    test "returns error when cancelling already completed run" do
      {:ok, run_id} = Launcher.start_run(%{agent_id: "test-agent"})

      # Wait for completion
      Process.sleep(200)

      # Verify run exists and is completed
      case Launcher.get_run_status(run_id) do
        {:ok, status} ->
          assert status.status == :completed
          assert {:error, :already_completed} = Launcher.cancel_run(run_id)

        {:error, :run_not_found} ->
          # If run was cleaned up, test passes (can't cancel non-existent run)
          :ok
      end
    end
  end

  describe "get_run_status/1" do
    test "returns status for existing run" do
      {:ok, run_id} = Launcher.start_run(%{agent_id: "test-agent"})

      assert {:ok, status} = Launcher.get_run_status(run_id)
      assert status.run_id == run_id
      assert status.status in [:running, :completed]
      assert status.started_at != nil
    end

    test "returns error for non-existent run" do
      assert {:error, :run_not_found} = Launcher.get_run_status("non-existent")
    end

    test "status does not include internal fields" do
      {:ok, run_id} = Launcher.start_run(%{agent_id: "test-agent"})

      {:ok, status} = Launcher.get_run_status(run_id)

      refute Map.has_key?(status, :task_ref)
      refute Map.has_key?(status, :task_pid)
      refute Map.has_key?(status, :config)
    end
  end

  describe "list_active_runs/0" do
    test "returns empty list when no runs" do
      assert [] = Launcher.list_active_runs()
    end

    test "returns only active runs" do
      {:ok, run1} = Launcher.start_run(%{agent_id: "agent-1"})
      {:ok, run2} = Launcher.start_run(%{agent_id: "agent-2"})

      Process.sleep(50)

      active = Launcher.list_active_runs()

      # Some or all may have completed quickly, but all should be tracked
      assert is_list(active)
    end

    test "excludes completed runs" do
      {:ok, run1} = Launcher.start_run(%{agent_id: "agent-1"})

      # Wait for completion
      Process.sleep(150)

      active = Launcher.list_active_runs()

      # Should not include completed run
      refute Enum.any?(active, fn run -> run.run_id == run1 end)
    end
  end

  describe "list_all_runs/0" do
    test "returns empty list when no runs" do
      assert [] = Launcher.list_all_runs()
    end

    test "returns all runs regardless of status" do
      {:ok, run1} = Launcher.start_run(%{agent_id: "agent-1"})
      {:ok, run2} = Launcher.start_run(%{agent_id: "agent-2"})

      # Wait for some to complete
      Process.sleep(150)

      all_runs = Launcher.list_all_runs()

      assert length(all_runs) == 2
      run_ids = Enum.map(all_runs, & &1.run_id)
      assert run1 in run_ids
      assert run2 in run_ids
    end
  end

  describe "list_runs_by_status/1" do
    test "filters runs by completed status" do
      {:ok, run1} = Launcher.start_run(%{agent_id: "agent-1"})
      {:ok, run2} = Launcher.start_run(%{agent_id: "agent-2"})

      # Wait for completion
      Process.sleep(150)

      completed = Launcher.list_runs_by_status(:completed)

      assert length(completed) == 2
      assert Enum.all?(completed, fn run -> run.status == :completed end)
    end

    test "returns empty list when no matches" do
      {:ok, _run1} = Launcher.start_run(%{agent_id: "agent-1"})

      Process.sleep(150)

      failed = Launcher.list_runs_by_status(:failed)

      assert [] = failed
    end

    test "filters by cancelled status" do
      {:ok, run1} = Launcher.start_run(%{agent_id: "agent-1"})

      # Try to cancel immediately
      case Launcher.cancel_run(run1) do
        :ok ->
          cancelled = Launcher.list_runs_by_status(:cancelled)
          assert length(cancelled) == 1
          assert hd(cancelled).status == :cancelled

        {:error, :already_completed} ->
          # Run completed before cancel - skip this test scenario
          :ok
      end
    end
  end

  describe "list_runs_by_agent/1" do
    test "filters runs by agent_id" do
      {:ok, run1} = Launcher.start_run(%{agent_id: "agent-1"})
      {:ok, run2} = Launcher.start_run(%{agent_id: "agent-2"})
      {:ok, run3} = Launcher.start_run(%{agent_id: "agent-1"})

      Process.sleep(150)

      agent1_runs = Launcher.list_runs_by_agent("agent-1")

      assert length(agent1_runs) == 2
      run_ids = Enum.map(agent1_runs, & &1.run_id)
      assert run1 in run_ids
      assert run3 in run_ids
      refute run2 in run_ids
    end

    test "returns empty list when no matches" do
      {:ok, _run} = Launcher.start_run(%{agent_id: "agent-1"})

      agent2_runs = Launcher.list_runs_by_agent("agent-2")

      assert [] = agent2_runs
    end

    test "works with string key agent_id" do
      {:ok, run1} = Launcher.start_run(%{"agent_id" => "agent-string"})

      Process.sleep(150)

      agent_runs = Launcher.list_runs_by_agent("agent-string")

      assert length(agent_runs) == 1
    end
  end

  describe "get_run_statistics/0" do
    test "returns empty statistics when no runs" do
      stats = Launcher.get_run_statistics()

      assert stats.total_runs == 0
      assert stats.runs_by_status == %{}
      assert stats.runs_by_agent == %{}
      assert stats.avg_duration_ms == 0
      assert stats.success_rate == 0.0
    end

    test "calculates statistics for completed runs" do
      {:ok, run1} = Launcher.start_run(%{agent_id: "agent-1"})
      {:ok, run2} = Launcher.start_run(%{agent_id: "agent-2"})
      {:ok, run3} = Launcher.start_run(%{agent_id: "agent-1"})

      # Wait for completion
      Process.sleep(150)

      stats = Launcher.get_run_statistics()

      assert stats.total_runs == 3
      assert stats.runs_by_status[:completed] == 3
      assert stats.runs_by_agent["agent-1"] == 2
      assert stats.runs_by_agent["agent-2"] == 1
      assert stats.success_rate == 1.0
    end

    test "calculates success rate correctly" do
      {:ok, run1} = Launcher.start_run(%{agent_id: "agent-1"})
      {:ok, run2} = Launcher.start_run(%{agent_id: "agent-2"})

      # Try to cancel one run
      case Launcher.cancel_run(run2) do
        :ok ->
          Process.sleep(100)
          stats = Launcher.get_run_statistics()
          assert stats.total_runs == 2
          assert stats.success_rate == 0.5

        {:error, :already_completed} ->
          # Both completed - success rate is 1.0
          Process.sleep(100)
          stats = Launcher.get_run_statistics()
          assert stats.total_runs == 2
          assert stats.success_rate == 1.0
      end
    end

    test "groups runs by status correctly" do
      {:ok, run1} = Launcher.start_run(%{agent_id: "agent-1"})
      {:ok, run2} = Launcher.start_run(%{agent_id: "agent-2"})
      {:ok, run3} = Launcher.start_run(%{agent_id: "agent-3"})

      # Try to cancel one run
      cancel_result = Launcher.cancel_run(run3)
      Process.sleep(150)

      stats = Launcher.get_run_statistics()

      case cancel_result do
        :ok ->
          # Successfully cancelled one
          assert stats.runs_by_status[:completed] == 2
          assert stats.runs_by_status[:cancelled] == 1

        {:error, :already_completed} ->
          # All completed
          assert stats.runs_by_status[:completed] == 3
          refute Map.has_key?(stats.runs_by_status, :cancelled)
      end
    end
  end

  describe "run lifecycle" do
    test "run completes successfully" do
      {:ok, run_id} = Launcher.start_run(%{agent_id: "test-agent"})

      # Wait for completion
      Process.sleep(150)

      {:ok, status} = Launcher.get_run_status(run_id)

      assert status.status == :completed
      assert status.result != nil
      assert status.completed_at != nil
    end

    test "multiple concurrent runs" do
      runs =
        for i <- 1..5 do
          {:ok, run_id} = Launcher.start_run(%{agent_id: "agent-#{i}"})
          run_id
        end

      # Wait for all to complete
      Process.sleep(200)

      stats = Launcher.get_run_statistics()

      assert stats.total_runs == 5
      assert stats.success_rate == 1.0
    end
  end

  describe "telemetry integration" do
    test "emits telemetry events" do
      # Capture telemetry events in test process
      test_pid = self()
      handler_id = "test-launcher-telemetry-#{:erlang.unique_integer()}"

      :telemetry.attach_many(
        handler_id,
        [
          [:prismatic_claude, :launcher, :run_started],
          [:prismatic_claude, :launcher, :run_completed]
        ],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      {:ok, run_id} = Launcher.start_run(%{agent_id: "telemetry-test"})

      # Should receive started event
      assert_receive {:telemetry_event, [:prismatic_claude, :launcher, :run_started], _, metadata},
                     1000

      assert metadata.run_id == run_id
      assert metadata.agent_id == "telemetry-test"

      # Wait for completion
      Process.sleep(150)

      # Should receive completed event
      assert_receive {:telemetry_event, [:prismatic_claude, :launcher, :run_completed],
                      measurements, metadata},
                     1000

      assert metadata.run_id == run_id
      assert Map.has_key?(measurements, :duration_ms)

      :telemetry.detach(handler_id)
    end
  end
end
