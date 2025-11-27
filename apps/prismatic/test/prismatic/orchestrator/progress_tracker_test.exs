defmodule Prismatic.Orchestrator.ProgressTrackerTest do
  use ExUnit.Case, async: false

  alias Prismatic.Orchestrator.ProgressTracker

  setup do
    # Start ProgressTracker with unique name
    {:ok, pid} =
      ProgressTracker.start_link(name: :"ProgressTracker_#{:erlang.unique_integer()}")

    %{tracker: pid}
  end

  describe "ProgressTracker.start_tracking/2" do
    test "starts tracking a job", %{tracker: tracker} do
      assert :ok = ProgressTracker.start_tracking("job-1", total_items: 1000)
    end

    test "prevents double tracking", %{tracker: tracker} do
      ProgressTracker.start_tracking("job-1")

      assert {:error, :already_tracking} = ProgressTracker.start_tracking("job-1")
    end

    test "tracks with estimated duration", %{tracker: tracker} do
      ProgressTracker.start_tracking("job-1", estimated_duration_ms: 60_000)

      {:ok, progress} = ProgressTracker.get_progress("job-1")

      assert progress.estimated_duration_ms == 60_000
      assert progress.eta_ms == 60_000
    end
  end

  describe "ProgressTracker.update_progress/3" do
    test "updates job progress percentage", %{tracker: tracker} do
      ProgressTracker.start_tracking("job-1")

      :ok = ProgressTracker.update_progress("job-1", 50.0)

      {:ok, progress} = ProgressTracker.get_progress("job-1")

      assert progress.percentage == 50.0
    end

    test "updates items processed", %{tracker: tracker} do
      ProgressTracker.start_tracking("job-1", total_items: 1000)

      :ok = ProgressTracker.update_progress("job-1", 50.0, items_processed: 500)

      {:ok, progress} = ProgressTracker.get_progress("job-1")

      assert progress.items_processed == 500
    end

    test "calculates ETA based on progress", %{tracker: tracker} do
      ProgressTracker.start_tracking("job-1")

      Process.sleep(100)

      :ok = ProgressTracker.update_progress("job-1", 50.0)

      {:ok, progress} = ProgressTracker.get_progress("job-1")

      # ETA should be approximately equal to elapsed time (50% done)
      assert progress.eta_ms != nil
      assert progress.eta_ms > 0
    end

    test "calculates throughput", %{tracker: tracker} do
      ProgressTracker.start_tracking("job-1", total_items: 1000)

      Process.sleep(100)

      :ok = ProgressTracker.update_progress("job-1", 50.0, items_processed: 500)

      {:ok, progress} = ProgressTracker.get_progress("job-1")

      # Throughput should be calculated (items/sec)
      assert progress.throughput_items_per_sec != nil
      assert progress.throughput_items_per_sec > 0
    end

    test "returns error for non-tracked job", %{tracker: tracker} do
      result = ProgressTracker.update_progress("nonexistent", 50.0)

      assert {:error, :not_tracking} = result
    end
  end

  describe "ProgressTracker.get_progress/1" do
    test "retrieves current progress", %{tracker: tracker} do
      ProgressTracker.start_tracking("job-1", total_items: 1000)
      ProgressTracker.update_progress("job-1", 75.0, items_processed: 750)

      {:ok, progress} = ProgressTracker.get_progress("job-1")

      assert progress.job_id == "job-1"
      assert progress.percentage == 75.0
      assert progress.items_processed == 750
      assert progress.total_items == 1000
      assert progress.status == :tracking
    end

    test "returns error for non-tracked job", %{tracker: tracker} do
      assert {:error, :not_found} = ProgressTracker.get_progress("nonexistent")
    end
  end

  describe "ProgressTracker.subscribe/2" do
    test "receives progress updates", %{tracker: tracker} do
      ProgressTracker.start_tracking("job-1")
      ProgressTracker.subscribe("job-1", self())

      ProgressTracker.update_progress("job-1", 50.0)

      assert_receive {:progress_update, "job-1", progress}
      assert progress.percentage == 50.0
    end

    test "multiple subscribers receive updates", %{tracker: tracker} do
      test_pid = self()

      spawn(fn ->
        ProgressTracker.subscribe("job-1", self())
        send(test_pid, {:subscribed, self()})

        receive do
          {:progress_update, _, _} = msg -> send(test_pid, msg)
        end
      end)

      receive do
        {:subscribed, _pid} -> :ok
      end

      ProgressTracker.start_tracking("job-1")
      ProgressTracker.subscribe("job-1", test_pid)

      ProgressTracker.update_progress("job-1", 75.0)

      # Should receive update from both subscribers
      assert_receive {:progress_update, "job-1", _}
      assert_receive {:progress_update, "job-1", _}
    end
  end

  describe "ProgressTracker.unsubscribe/2" do
    test "stops receiving updates after unsubscribe", %{tracker: tracker} do
      ProgressTracker.start_tracking("job-1")
      ProgressTracker.subscribe("job-1", self())
      ProgressTracker.unsubscribe("job-1", self())

      ProgressTracker.update_progress("job-1", 50.0)

      refute_receive {:progress_update, _, _}, 100
    end
  end

  describe "ProgressTracker.complete_tracking/1" do
    test "marks job as completed", %{tracker: tracker} do
      ProgressTracker.start_tracking("job-1")
      ProgressTracker.update_progress("job-1", 90.0)

      :ok = ProgressTracker.complete_tracking("job-1")

      {:ok, progress} = ProgressTracker.get_progress("job-1")

      assert progress.status == :completed
      assert progress.percentage == 100.0
    end

    test "notifies subscribers of completion", %{tracker: tracker} do
      ProgressTracker.start_tracking("job-1")
      ProgressTracker.subscribe("job-1", self())

      ProgressTracker.complete_tracking("job-1")

      assert_receive {:progress_complete, "job-1", progress}
      assert progress.status == :completed
    end
  end

  describe "ProgressTracker.fail_tracking/2" do
    test "marks job as failed", %{tracker: tracker} do
      ProgressTracker.start_tracking("job-1")

      :ok = ProgressTracker.fail_tracking("job-1", "timeout")

      {:ok, progress} = ProgressTracker.get_progress("job-1")

      assert progress.status == :failed
    end

    test "notifies subscribers of failure", %{tracker: tracker} do
      ProgressTracker.start_tracking("job-1")
      ProgressTracker.subscribe("job-1", self())

      ProgressTracker.fail_tracking("job-1", "error occurred")

      assert_receive {:progress_failed, "job-1", "error occurred", progress}
      assert progress.status == :failed
    end
  end

  describe "ProgressTracker.get_history/1" do
    test "tracks progress history", %{tracker: tracker} do
      ProgressTracker.start_tracking("job-1")

      ProgressTracker.update_progress("job-1", 25.0)
      ProgressTracker.update_progress("job-1", 50.0)
      ProgressTracker.update_progress("job-1", 75.0)

      {:ok, history} = ProgressTracker.get_history("job-1")

      assert length(history) == 3
      [latest | _rest] = history
      assert latest.percentage == 75.0
    end

    test "limits history to configured size", %{tracker: tracker} do
      ProgressTracker.start_tracking("job-1")

      # Update 150 times (limit is 100)
      Enum.each(1..150, fn i ->
        ProgressTracker.update_progress("job-1", Float.round(i / 150 * 100, 2))
      end)

      {:ok, history} = ProgressTracker.get_history("job-1")

      assert length(history) <= 100
    end
  end

  describe "ProgressTracker.metrics/0" do
    test "provides tracker metrics", %{tracker: tracker} do
      ProgressTracker.start_tracking("job-1")
      ProgressTracker.start_tracking("job-2")
      ProgressTracker.complete_tracking("job-1")

      {:ok, metrics} = ProgressTracker.metrics()

      assert metrics.total_jobs_tracked == 2
      assert metrics.active_jobs == 1
      assert metrics.completed_jobs == 1
    end
  end

  describe "ProgressTracker integration" do
    test "complete tracking workflow", %{tracker: tracker} do
      # Start tracking
      ProgressTracker.start_tracking("job-1",
        total_items: 1000,
        estimated_duration_ms: 10_000
      )

      # Subscribe to updates
      ProgressTracker.subscribe("job-1", self())

      # Simulate progress updates
      ProgressTracker.update_progress("job-1", 25.0, items_processed: 250)
      assert_receive {:progress_update, "job-1", progress_25}
      assert progress_25.percentage == 25.0

      Process.sleep(50)

      ProgressTracker.update_progress("job-1", 50.0, items_processed: 500)
      assert_receive {:progress_update, "job-1", progress_50}
      assert progress_50.percentage == 50.0
      assert progress_50.throughput_items_per_sec > 0

      Process.sleep(50)

      ProgressTracker.update_progress("job-1", 100.0, items_processed: 1000)
      assert_receive {:progress_update, "job-1", progress_100}

      # Complete tracking
      ProgressTracker.complete_tracking("job-1")
      assert_receive {:progress_complete, "job-1", final_progress}
      assert final_progress.status == :completed

      # Verify history
      {:ok, history} = ProgressTracker.get_history("job-1")
      assert length(history) == 3
    end
  end
end
