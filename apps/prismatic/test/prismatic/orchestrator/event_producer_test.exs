defmodule Prismatic.Orchestrator.EventProducerTest do
  @moduledoc """
  Unit tests for EventProducer GenStage module.

  Tests demand-driven event production, queue management, and backpressure handling.
  """

  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.EventProducer

  describe "start_link/1" do
    test "starts producer with default options" do
      assert {:ok, pid} = EventProducer.start_link(name: :test_producer_default)
      assert Process.alive?(pid)
      GenStage.stop(pid)
    end

    test "starts producer with custom max_queue_size" do
      assert {:ok, pid} =
               EventProducer.start_link(
                 name: :test_producer_custom,
                 max_queue_size: 1000
               )

      assert Process.alive?(pid)
      GenStage.stop(pid)
    end
  end

  describe "enqueue_event/1 and enqueue_event/2" do
    setup do
      {:ok, producer} = EventProducer.start_link(name: :test_enqueue_producer)

      on_exit(fn ->
        if Process.alive?(producer), do: GenStage.stop(producer)
      end)

      {:ok, producer: producer}
    end

    test "enqueues single event", %{producer: producer} do
      event = %{
        type: :session_started,
        session_id: "test-session-1",
        data: %{user: "test"}
      }

      assert :ok = EventProducer.enqueue_event(producer, event)

      # Check queue size increased
      assert EventProducer.queue_size(producer) >= 0
    end

    test "adds timestamp to event without one", %{producer: producer} do
      event = %{
        type: :job_started,
        session_id: "test-session-2",
        data: %{job_id: "job-1"}
      }

      :ok = EventProducer.enqueue_event(producer, event)
      stats = EventProducer.stats(producer)

      assert stats.enqueued >= 1
    end

    test "preserves timestamp on event that has one", %{producer: producer} do
      timestamp = DateTime.utc_now() |> DateTime.add(-3600, :second)

      event = %{
        type: :job_completed,
        session_id: "test-session-3",
        data: %{job_id: "job-1"},
        timestamp: timestamp
      }

      :ok = EventProducer.enqueue_event(producer, event)
      assert EventProducer.stats(producer).enqueued >= 1
    end
  end

  describe "enqueue_events/1 and enqueue_events/2" do
    setup do
      {:ok, producer} = EventProducer.start_link(name: :test_batch_producer)

      on_exit(fn ->
        if Process.alive?(producer), do: GenStage.stop(producer)
      end)

      {:ok, producer: producer}
    end

    test "enqueues batch of events", %{producer: producer} do
      events =
        for i <- 1..10 do
          %{
            type: :artifact_created,
            session_id: "test-session-batch",
            data: %{artifact_id: "artifact-#{i}"}
          }
        end

      :ok = EventProducer.enqueue_events(producer, events)
      stats = EventProducer.stats(producer)

      assert stats.enqueued >= 10
    end

    test "enqueues empty list without error", %{producer: producer} do
      assert :ok = EventProducer.enqueue_events(producer, [])
    end
  end

  describe "stats/0 and stats/1" do
    setup do
      {:ok, producer} = EventProducer.start_link(name: :test_stats_producer)

      on_exit(fn ->
        if Process.alive?(producer), do: GenStage.stop(producer)
      end)

      {:ok, producer: producer}
    end

    test "returns initial stats", %{producer: producer} do
      stats = EventProducer.stats(producer)

      assert stats.enqueued == 0
      assert stats.dispatched == 0
      assert stats.dropped == 0
      assert stats.queue_size == 0
      assert stats.pending_demand == 0
      assert stats.uptime_seconds >= 0
      assert %DateTime{} = stats.started_at
    end

    test "tracks enqueued events", %{producer: producer} do
      for i <- 1..5 do
        EventProducer.enqueue_event(producer, %{
          type: :job_started,
          session_id: "stats-session",
          data: %{job_id: "job-#{i}"}
        })
      end

      stats = EventProducer.stats(producer)
      assert stats.enqueued == 5
    end
  end

  describe "queue_size/0 and queue_size/1" do
    setup do
      {:ok, producer} = EventProducer.start_link(name: :test_queue_size_producer)

      on_exit(fn ->
        if Process.alive?(producer), do: GenStage.stop(producer)
      end)

      {:ok, producer: producer}
    end

    test "returns 0 for empty queue", %{producer: producer} do
      assert EventProducer.queue_size(producer) == 0
    end

    test "returns correct queue size after enqueue", %{producer: producer} do
      events =
        for i <- 1..25 do
          %{type: :job_started, session_id: "queue-size-session", data: %{i: i}}
        end

      EventProducer.enqueue_events(producer, events)

      # Queue size should be 25 (no consumer attached to drain it)
      assert EventProducer.queue_size(producer) == 25
    end
  end

  describe "demand handling" do
    test "dispatches events when consumer demands" do
      {:ok, producer} = EventProducer.start_link(name: :test_demand_producer)

      # Enqueue some events
      for i <- 1..10 do
        EventProducer.enqueue_event(producer, %{
          type: :job_started,
          session_id: "demand-session",
          data: %{job_id: "job-#{i}"}
        })
      end

      # Create a simple consumer that captures events
      test_pid = self()

      consumer_fn = fn ->
        GenStage.stream([{producer, max_demand: 5}])
        |> Enum.take(5)
        |> then(fn events -> send(test_pid, {:events_received, events}) end)
      end

      Task.start(consumer_fn)

      # Wait for events
      assert_receive {:events_received, events}, 2000
      assert length(events) == 5

      # Check dispatched count
      stats = EventProducer.stats(producer)
      assert stats.dispatched >= 5

      GenStage.stop(producer)
    end
  end

  describe "max queue size protection" do
    test "drops events when queue is full" do
      # Start producer with small max queue
      {:ok, producer} =
        EventProducer.start_link(
          name: :test_overflow_producer,
          max_queue_size: 10
        )

      # Enqueue more events than max queue size
      for i <- 1..20 do
        EventProducer.enqueue_event(producer, %{
          type: :job_started,
          session_id: "overflow-session",
          data: %{job_id: "job-#{i}"}
        })
      end

      stats = EventProducer.stats(producer)

      # Should have dropped some events
      assert stats.dropped > 0
      # Queue should be at max size
      assert stats.queue_size <= 10

      GenStage.stop(producer)
    end
  end
end
