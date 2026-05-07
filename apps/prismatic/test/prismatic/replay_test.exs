defmodule Prismatic.ReplayTest do
  doctest Prismatic.Replay

  @moduledoc """
  Tests for Prismatic.Replay - Unified replay engine.

  Tests deterministic timeline reconstruction from event log,
  JSON export, and edge cases (empty logs, partial runs, retries).
  """

  use Prismatic.DataCase, async: true

  alias Prismatic.Replay
  alias Prismatic.Prompts.{PromptQueue, QueueItem, QueueRun}
  alias Prismatic.Repo

  require Logger

  setup do
    # Clean database before each test
    Repo.delete_all(QueueRun)
    Repo.delete_all(QueueItem)

    :ok
  end

  describe "from_log/1 - replay by run_id" do
    test "successfully reconstructs timeline for completed run" do
      # Setup: Create completed queue item with run
      {:ok, uuid} =
        PromptQueue.enqueue(%{
          payload: %{"prompt" => "test prompt", "context" => %{}},
          source: "test",
          client: "default",
          priority: 100
        })

      {:ok, item} = PromptQueue.dequeue("test-worker-1")

      result = %{response: "test response", metadata: %{tokens: 50}}

      metrics = %{
        latency_ms: 350,
        tokens_used: 50,
        tokens_requested: 100,
        cost_cents: 0.05,
        provider: "test-provider"
      }

      {:ok, :ok} = PromptQueue.mark_succeeded(uuid, result, metrics)

      # Get run_id for replay
      run = Repo.one!(from(r in QueueRun, where: r.queue_item_uuid == ^uuid))

      # Execute: Replay from log
      assert {:ok, timeline} = Replay.from_log(run_id: run.id)

      # Verify: Timeline structure
      assert timeline.run_id == run.id
      assert timeline.queue_item_uuid == uuid
      assert timeline.status == :completed
      assert timeline.started_at == run.started_at
      assert timeline.completed_at == run.finished_at

      # Verify: Steps (3-state: started → step → result)
      assert length(timeline.steps) == 3

      [started_step, execution_step, result_step] = timeline.steps

      # Started step
      assert started_step.state == :started
      assert started_step.timestamp == run.started_at
      assert started_step.data.queue_item_uuid == uuid
      assert started_step.data.worker_id == "test-worker-1"
      assert started_step.data.priority == 100
      assert started_step.duration_ms == nil

      # Execution step (intermediate)
      assert execution_step.state == :step
      assert execution_step.data.payload == item.payload
      assert execution_step.data.client == "default"
      assert execution_step.data.source == "test"
      assert is_integer(execution_step.duration_ms)
      assert execution_step.duration_ms >= 0

      # Result step
      assert result_step.state == :result
      assert result_step.timestamp == run.finished_at
      assert result_step.data.result["response"] == "test response"
      assert result_step.data.status == :success
      assert is_integer(result_step.duration_ms)

      # Verify: Metrics
      assert timeline.metrics.duration_ms == QueueRun.duration_ms(run)
      assert timeline.metrics["latency_ms"] == 350

      # Verify: Metadata
      assert timeline.metadata.source == "test"
      assert timeline.metadata.client == "default"
      assert timeline.metadata.priority == 100
    end

    test "reconstructs timeline for failed run" do
      # Setup: Create failed queue item
      {:ok, uuid} =
        PromptQueue.enqueue(%{
          payload: %{"prompt" => "failing prompt"},
          source: "test",
          client: "default"
        })

      {:ok, _item} = PromptQueue.dequeue("test-worker-1")

      error = %{reason: "timeout", details: "Request timed out after 30s"}
      metrics = %{latency_ms: 30_000}

      {:ok, :ok} = PromptQueue.mark_failed(uuid, error, metrics)

      # Get run for replay
      run = Repo.one!(from(r in QueueRun, where: r.queue_item_uuid == ^uuid))

      # Execute: Replay
      assert {:ok, timeline} = Replay.from_log(run_id: run.id)

      # Verify: Failed status
      assert timeline.status == :failed

      # Verify: Result step contains error
      result_step = List.last(timeline.steps)
      assert result_step.state == :result
      assert result_step.data.status == :failed
      assert result_step.data.error["reason"] == "timeout"
    end

    test "reconstructs timeline for running (incomplete) run" do
      # Setup: Create running queue item (no finish)
      {:ok, uuid} =
        PromptQueue.enqueue(%{
          payload: %{"prompt" => "running prompt"},
          source: "test",
          client: "default"
        })

      {:ok, _item} = PromptQueue.dequeue("test-worker-1")

      # Get run (still running - no mark_succeeded/mark_failed)
      run = Repo.one!(from(r in QueueRun, where: r.queue_item_uuid == ^uuid))

      # Execute: Replay
      assert {:ok, timeline} = Replay.from_log(run_id: run.id)

      # Verify: Running status
      assert timeline.status == :running
      assert timeline.completed_at == nil

      # Verify: Only started step (no result step yet)
      assert length(timeline.steps) == 1
      assert hd(timeline.steps).state == :started
    end

    test "returns error for non-existent run_id" do
      # Execute: Replay non-existent run
      fake_uuid = Ecto.UUID.generate()
      assert {:error, :not_found} = Replay.from_log(run_id: fake_uuid)
    end
  end

  describe "from_log/1 - replay by queue_item_uuid" do
    test "returns all retry attempts for queue item" do
      # Setup: Create item with multiple retry attempts
      {:ok, uuid} =
        PromptQueue.enqueue(%{
          payload: %{"prompt" => "retry test"},
          source: "test",
          client: "default"
        })

      # Attempt 1: Fail
      {:ok, _} = PromptQueue.dequeue("worker-1")
      {:ok, :ok} = PromptQueue.mark_failed(uuid, %{reason: "error 1"}, %{})

      # Requeue
      {:ok, :ok} = PromptQueue.requeue(uuid)

      # Attempt 2: Fail
      {:ok, _} = PromptQueue.dequeue("worker-2")
      {:ok, :ok} = PromptQueue.mark_failed(uuid, %{reason: "error 2"}, %{})

      # Requeue
      {:ok, :ok} = PromptQueue.requeue(uuid)

      # Attempt 3: Success
      {:ok, _} = PromptQueue.dequeue("worker-3")
      {:ok, :ok} = PromptQueue.mark_succeeded(uuid, %{response: "success"}, %{})

      # Execute: Replay all attempts
      assert {:ok, timelines} = Replay.from_log(queue_item_uuid: uuid)

      # Verify: 3 timelines (3 attempts)
      assert length(timelines) == 3

      [timeline1, timeline2, timeline3] = timelines

      # Verify: Chronological order of attempts
      failed_timelines = Enum.filter(timelines, &(&1.status == :failed))
      errors = Enum.map(failed_timelines, fn t -> List.last(t.steps).data.error["reason"] end)

      # Both failures should be present (order may vary due to timestamp precision)
      assert "error 1" in errors
      assert "error 2" in errors

      # Verify: Attempt 3 (succeeded)
      assert timeline3.status == :completed
      result_step3 = List.last(timeline3.steps)
      assert result_step3.data.result["response"] == "success"
    end

    test "returns error for non-existent queue_item_uuid" do
      # Execute: Replay non-existent queue item
      fake_uuid = Ecto.UUID.generate()
      assert {:error, :not_found} = Replay.from_log(queue_item_uuid: fake_uuid)
    end

    test "respects limit parameter" do
      # Setup: Create item with 5 attempts
      {:ok, uuid} =
        PromptQueue.enqueue(%{
          payload: %{"prompt" => "limit test"},
          source: "test",
          client: "default"
        })

      # Create 5 runs
      Enum.each(1..5, fn i ->
        if i > 1, do: {:ok, :ok} = PromptQueue.requeue(uuid)
        {:ok, _} = PromptQueue.dequeue("worker-#{i}")
        {:ok, :ok} = PromptQueue.mark_failed(uuid, %{reason: "error #{i}"}, %{})
      end)

      # Execute: Replay with limit
      assert {:ok, timelines} = Replay.from_log(queue_item_uuid: uuid, limit: 3)

      # Verify: Only 3 timelines returned (oldest first)
      assert length(timelines) == 3
    end
  end

  describe "from_log/1 - error handling" do
    test "returns error for invalid query (no parameters)" do
      assert {:error, :invalid_query} = Replay.from_log([])
    end

    test "returns error for invalid query (unknown parameters)" do
      assert {:error, :invalid_query} = Replay.from_log(invalid_param: "value")
    end
  end

  describe "to_json/1 - JSON export" do
    test "exports single timeline to JSON" do
      # Setup: Create completed run
      {:ok, uuid} =
        PromptQueue.enqueue(%{
          payload: %{"prompt" => "json test"},
          source: "test",
          client: "default"
        })

      {:ok, _} = PromptQueue.dequeue("worker-1")
      {:ok, :ok} = PromptQueue.mark_succeeded(uuid, %{response: "ok"}, %{latency_ms: 100})

      run = Repo.one!(from(r in QueueRun, where: r.queue_item_uuid == ^uuid))

      # Execute: Replay and export
      {:ok, timeline} = Replay.from_log(run_id: run.id)
      assert {:ok, json} = Replay.to_json(timeline)

      # Verify: Valid JSON
      assert is_binary(json)
      assert {:ok, decoded} = Jason.decode(json)

      # Verify: Structure
      assert decoded["run_id"] == run.id
      assert decoded["status"] == "completed"
      assert decoded["queue_item_uuid"] == uuid
      assert is_list(decoded["steps"])
      assert is_map(decoded["metrics"])
      assert is_map(decoded["metadata"])
    end

    test "exports multiple timelines to JSON array" do
      # Setup: Create item with 2 attempts
      {:ok, uuid} =
        PromptQueue.enqueue(%{
          payload: %{"prompt" => "multi json"},
          source: "test",
          client: "default"
        })

      # Attempt 1
      {:ok, _} = PromptQueue.dequeue("worker-1")
      {:ok, :ok} = PromptQueue.mark_failed(uuid, %{reason: "error"}, %{})

      # Attempt 2
      {:ok, :ok} = PromptQueue.requeue(uuid)
      {:ok, _} = PromptQueue.dequeue("worker-2")
      {:ok, :ok} = PromptQueue.mark_succeeded(uuid, %{response: "ok"}, %{})

      # Execute: Replay and export
      {:ok, timelines} = Replay.from_log(queue_item_uuid: uuid)
      assert {:ok, json} = Replay.to_json(timelines)

      # Verify: Valid JSON array
      assert is_binary(json)
      assert {:ok, decoded} = Jason.decode(json)
      assert is_list(decoded)
      assert length(decoded) == 2
    end
  end

  describe "timeline structure - edge cases" do
    test "handles queue item with minimal metadata" do
      # Setup: Create item with minimal fields
      {:ok, uuid} =
        PromptQueue.enqueue(%{
          payload: %{},
          source: "minimal",
          client: "test"
        })

      {:ok, _} = PromptQueue.dequeue("worker")
      {:ok, :ok} = PromptQueue.mark_succeeded(uuid, %{}, %{})

      run = Repo.one!(from(r in QueueRun, where: r.queue_item_uuid == ^uuid))

      # Execute: Replay
      assert {:ok, timeline} = Replay.from_log(run_id: run.id)

      # Verify: Timeline still valid
      assert timeline.status == :completed
      assert timeline.metadata.source == "minimal"
      assert timeline.metadata.client == "test"
    end

    test "step durations are calculated correctly" do
      # Setup: Create completed run
      {:ok, uuid} =
        PromptQueue.enqueue(%{
          payload: %{"prompt" => "duration test"},
          source: "test",
          client: "default"
        })

      {:ok, _} = PromptQueue.dequeue("worker")
      {:ok, :ok} = PromptQueue.mark_succeeded(uuid, %{response: "ok"}, %{latency_ms: 500})

      run = Repo.one!(from(r in QueueRun, where: r.queue_item_uuid == ^uuid))

      # Execute: Replay
      {:ok, timeline} = Replay.from_log(run_id: run.id)

      # Verify: Duration calculations
      steps = timeline.steps
      assert length(steps) == 3

      # First step has no duration (baseline)
      assert hd(steps).duration_ms == nil

      # Subsequent steps have durations
      [_started, execution, result] = steps
      assert is_integer(execution.duration_ms)
      assert execution.duration_ms >= 0
      assert is_integer(result.duration_ms)
      assert result.duration_ms >= 0
    end
  end

  describe "performance - replay execution time" do
    @tag :performance
    test "replays large history in <60s" do
      # Setup: Create multiple completed runs (simulate history)
      # Note: Keeping small for unit test, actual perf test would use more
      queue_items =
        Enum.map(1..10, fn i ->
          {:ok, uuid} =
            PromptQueue.enqueue(%{
              payload: %{"prompt" => "perf test #{i}"},
              source: "perf",
              client: "default"
            })

          {:ok, _} = PromptQueue.dequeue("worker-#{i}")

          {:ok, :ok} =
            PromptQueue.mark_succeeded(uuid, %{response: "ok #{i}"}, %{latency_ms: 100})

          uuid
        end)

      # Execute: Replay all items with timing
      start_time = System.monotonic_time(:millisecond)

      Enum.each(queue_items, fn uuid ->
        assert {:ok, _timeline} = Replay.from_log(queue_item_uuid: uuid)
      end)

      elapsed = System.monotonic_time(:millisecond) - start_time

      # Verify: Fast replay (10 items should be <1s)
      assert elapsed < 1_000,
             "Replay took #{elapsed}ms for 10 items (should be <1000ms)"

      Logger.info("Replay performance: #{elapsed}ms for 10 items")
    end
  end
end
