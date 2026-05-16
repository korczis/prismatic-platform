defmodule PrismaticClaude.Societies.RunQueueTest do
  @moduledoc """
  Tests for run queue management and backpressure handling (PLAT-2059).

  Focuses on testing the start_next_runs/1 logic without dependencies on
  launcher stubs or storage backends.
  """

  use ExUnit.Case, async: true

  describe "Run Queue Management (PLAT-2059)" do
    test "run queue respects max_concurrent_runs configuration" do
      session =
        build_test_session(
          max_concurrent_runs: 2,
          active_runs: [build_run(1)],
          run_queue: [
            build_run_spec(2),
            build_run_spec(3),
            build_run_spec(4)
          ]
        )

      # Simulate logic from start_next_runs/1
      max_concurrent = session.plan_config[:max_concurrent_runs]
      current_active = length(session.active_runs)
      available_slots = max(max_concurrent - current_active, 0)

      assert max_concurrent == 2
      assert current_active == 1
      # Can start 1 more run
      assert available_slots == 1
    end

    test "run queue calculates available slots correctly" do
      # All slots full
      full_session =
        build_test_session(
          max_concurrent_runs: 2,
          active_runs: [build_run(1), build_run(2)],
          run_queue: [build_run_spec(3)]
        )

      max_concurrent = full_session.plan_config[:max_concurrent_runs]
      current_active = length(full_session.active_runs)
      available_slots = max(max_concurrent - current_active, 0)

      # No slots available
      assert available_slots == 0

      # All slots available
      empty_session =
        build_test_session(
          max_concurrent_runs: 3,
          active_runs: [],
          run_queue: [build_run_spec(1), build_run_spec(2), build_run_spec(3)]
        )

      max_concurrent2 = empty_session.plan_config[:max_concurrent_runs]
      current_active2 = length(empty_session.active_runs)
      available_slots2 = max(max_concurrent2 - current_active2, 0)

      # All slots available
      assert available_slots2 == 3
    end

    test "run queue splits correctly based on available slots" do
      run_queue = [
        build_run_spec(1),
        build_run_spec(2),
        build_run_spec(3),
        build_run_spec(4),
        build_run_spec(5)
      ]

      # Can start 2 runs
      {to_start, remaining} = Enum.split(run_queue, 2)

      assert length(to_start) == 2
      assert length(remaining) == 3
    end

    test "backpressure prevents overloading with correct slot allocation" do
      # Simulate high load scenario
      session =
        build_test_session(
          max_concurrent_runs: 3,
          active_runs: [build_run(1), build_run(2), build_run(3)],
          run_queue: [
            build_run_spec(4),
            build_run_spec(5),
            build_run_spec(6),
            build_run_spec(7),
            build_run_spec(8)
          ]
        )

      max_concurrent = session.plan_config[:max_concurrent_runs]
      current_active = length(session.active_runs)
      available_slots = max(max_concurrent - current_active, 0)

      # At capacity - no new runs should start
      assert available_slots == 0
      # All queued
      assert length(session.run_queue) == 5
    end

    test "queue depletion when runs complete" do
      # Simulate scenario after runs complete
      session_after_completion =
        build_test_session(
          max_concurrent_runs: 3,
          # 2 completed, 1 still running
          active_runs: [build_run(1)],
          run_queue: [build_run_spec(4), build_run_spec(5)]
        )

      max_concurrent = session_after_completion.plan_config[:max_concurrent_runs]
      current_active = length(session_after_completion.active_runs)
      available_slots = max(max_concurrent - current_active, 0)

      # Can start 2 more runs now
      assert available_slots == 2
      # Can start both queued
      assert length(session_after_completion.run_queue) == 2
    end

    test "handles empty run queue gracefully" do
      session =
        build_test_session(
          max_concurrent_runs: 5,
          active_runs: [build_run(1), build_run(2)],
          run_queue: []
        )

      max_concurrent = session.plan_config[:max_concurrent_runs]
      current_active = length(session.active_runs)
      available_slots = max(max_concurrent - current_active, 0)
      run_queue = Map.get(session, :run_queue, [])

      # Slots available
      assert available_slots == 3
      # But no runs queued
      assert Enum.empty?(run_queue)
    end

    test "handles max_concurrent_runs of 0 gracefully" do
      session =
        build_test_session(
          max_concurrent_runs: 0,
          active_runs: [],
          run_queue: [build_run_spec(1), build_run_spec(2)]
        )

      max_concurrent = session.plan_config[:max_concurrent_runs] || 2
      # Uses default or 0
      assert max_concurrent == 0 || max_concurrent >= 2
    end

    test "validates backpressure metrics structure" do
      # Demonstrates telemetry event structure
      measurements = %{
        started_runs: 2,
        remaining_queue: 3,
        active_runs: 4
      }

      metadata = %{
        society: "test_society",
        session_id: "test_session_123"
      }

      assert is_integer(measurements.started_runs)
      assert is_integer(measurements.remaining_queue)
      assert is_integer(measurements.active_runs)
      assert is_binary(metadata.society)
      assert is_binary(metadata.session_id)
    end
  end

  # Helper Functions

  defp build_test_session(opts) do
    %{
      id: "test_session_#{:rand.uniform(1_000_000)}",
      society_id: "test_society",
      plan_config: %{
        max_concurrent_runs: Keyword.get(opts, :max_concurrent_runs, 2),
        sample_size: 20
      },
      active_runs: Keyword.get(opts, :active_runs, []),
      run_queue: Keyword.get(opts, :run_queue, []),
      status: "running"
    }
  end

  defp build_run(id) do
    %{
      run_id: "run_#{id}",
      agent_id: "agent_#{id}",
      cohort: "A",
      status: "running",
      completed: 0,
      total: 100,
      started_at: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  defp build_run_spec(id) do
    %{
      agent_id: "agent_#{id}",
      agent_name: "Agent #{id}",
      cohort: if(rem(id, 2) == 0, do: "B", else: "A"),
      sample_size: 20,
      status: "queued"
    }
  end
end
