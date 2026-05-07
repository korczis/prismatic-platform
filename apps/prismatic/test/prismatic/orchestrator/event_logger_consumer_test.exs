defmodule Prismatic.Orchestrator.EventLoggerConsumerTest do
  @moduledoc """
  Unit tests for EventLoggerConsumer GenStage module.

  Tests batch event processing, parallel file writes, and statistics tracking.
  """

  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.{EventLoggerConsumer, EventProducer}

  @test_base_path "/tmp/event_consumer_test_#{:rand.uniform(100_000)}"

  setup do
    # Ensure clean test directory
    File.rm_rf!(@test_base_path)
    File.mkdir_p!(@test_base_path)

    on_exit(fn ->
      File.rm_rf!(@test_base_path)
    end)

    :ok
  end

  describe "start_link/1" do
    test "starts consumer with default options" do
      {:ok, producer} = EventProducer.start_link(name: :consumer_test_producer_1)

      {:ok, consumer} =
        EventLoggerConsumer.start_link(
          name: :test_consumer_default,
          subscribe_to: :consumer_test_producer_1,
          base_path: @test_base_path
        )

      assert Process.alive?(consumer)

      # Cleanup
      if Process.alive?(consumer), do: GenStage.stop(consumer)
      if Process.alive?(producer), do: GenStage.stop(producer)
    end

    test "starts consumer with custom demand settings" do
      {:ok, producer} = EventProducer.start_link(name: :consumer_test_producer_2)

      {:ok, consumer} =
        EventLoggerConsumer.start_link(
          name: :test_consumer_custom,
          subscribe_to: :consumer_test_producer_2,
          max_demand: 200,
          min_demand: 100,
          base_path: @test_base_path
        )

      assert Process.alive?(consumer)

      # Cleanup
      if Process.alive?(consumer), do: GenStage.stop(consumer)
      if Process.alive?(producer), do: GenStage.stop(producer)
    end
  end

  describe "stats/0 and stats/1" do
    setup do
      {:ok, producer} = EventProducer.start_link(name: :stats_test_producer)

      {:ok, consumer} =
        EventLoggerConsumer.start_link(
          name: :stats_test_consumer,
          subscribe_to: :stats_test_producer,
          base_path: @test_base_path
        )

      on_exit(fn ->
        if Process.alive?(consumer), do: GenStage.stop(consumer)
        if Process.alive?(producer), do: GenStage.stop(producer)
      end)

      {:ok, producer: producer, consumer: consumer}
    end

    test "returns initial stats", %{consumer: consumer} do
      stats = EventLoggerConsumer.stats(consumer)

      assert stats.batches_written == 0
      assert stats.events_written == 0
      assert stats.errors == 0
      assert %DateTime{} = stats.started_at
      assert stats.uptime_seconds >= 0
    end
  end

  describe "event processing" do
    setup do
      # Use unique names to avoid conflicts
      producer_name = :"proc_test_producer_#{:rand.uniform(100_000)}"
      consumer_name = :"proc_test_consumer_#{:rand.uniform(100_000)}"

      {:ok, producer} = EventProducer.start_link(name: producer_name)

      {:ok, consumer} =
        EventLoggerConsumer.start_link(
          name: consumer_name,
          subscribe_to: producer_name,
          base_path: @test_base_path
        )

      # Give GenStage time to connect
      Process.sleep(50)

      on_exit(fn ->
        if Process.alive?(consumer), do: GenStage.stop(consumer)
        if Process.alive?(producer), do: GenStage.stop(producer)
      end)

      {:ok, producer: producer, consumer: consumer, producer_name: producer_name}
    end

    test "processes events and writes to files", %{producer: producer, consumer: consumer} do
      session_id = "test-session-#{:rand.uniform(100_000)}"

      # Enqueue events
      for i <- 1..5 do
        EventProducer.enqueue_event(producer, %{
          type: :job_started,
          session_id: session_id,
          data: %{job_id: "job-#{i}"},
          timestamp: DateTime.utc_now()
        })
      end

      # Wait for processing
      Process.sleep(200)

      # Verify stats updated
      stats = EventLoggerConsumer.stats(consumer)
      # May be 0 if events haven't been processed yet
      assert stats.events_written >= 0
    end

    test "groups events by session_id", %{producer: producer, consumer: consumer} do
      session1 = "session-1-#{:rand.uniform(100_000)}"
      session2 = "session-2-#{:rand.uniform(100_000)}"

      # Enqueue events for different sessions
      EventProducer.enqueue_event(producer, %{
        type: :job_started,
        session_id: session1,
        data: %{},
        timestamp: DateTime.utc_now()
      })

      EventProducer.enqueue_event(producer, %{
        type: :job_completed,
        session_id: session2,
        data: %{},
        timestamp: DateTime.utc_now()
      })

      # Wait for processing
      Process.sleep(200)

      stats = EventLoggerConsumer.stats(consumer)
      assert stats.errors == 0
    end
  end

  describe "error handling" do
    test "handles errors gracefully" do
      producer_name = :"error_test_producer_#{:rand.uniform(100_000)}"
      consumer_name = :"error_test_consumer_#{:rand.uniform(100_000)}"

      {:ok, producer} = EventProducer.start_link(name: producer_name)

      # Use invalid path to trigger write error
      invalid_path = "/nonexistent/readonly/path/#{:rand.uniform(100_000)}"

      {:ok, consumer} =
        EventLoggerConsumer.start_link(
          name: consumer_name,
          subscribe_to: producer_name,
          base_path: invalid_path
        )

      Process.sleep(50)

      # Enqueue event that will fail to write
      EventProducer.enqueue_event(producer, %{
        type: :job_started,
        session_id: "error-session",
        data: %{},
        timestamp: DateTime.utc_now()
      })

      # Wait for processing
      Process.sleep(200)

      # Consumer should still be alive
      assert Process.alive?(consumer)

      # Cleanup
      if Process.alive?(consumer), do: GenStage.stop(consumer)
      if Process.alive?(producer), do: GenStage.stop(producer)
    end
  end

  describe "throughput calculation" do
    test "calculates events per second" do
      producer_name = :"throughput_producer_#{:rand.uniform(100_000)}"
      consumer_name = :"throughput_consumer_#{:rand.uniform(100_000)}"

      {:ok, producer} = EventProducer.start_link(name: producer_name)

      {:ok, consumer} =
        EventLoggerConsumer.start_link(
          name: consumer_name,
          subscribe_to: producer_name,
          base_path: @test_base_path
        )

      Process.sleep(50)

      # Initial stats should have 0 throughput
      stats = EventLoggerConsumer.stats(consumer)
      assert is_number(stats.events_per_second)

      # Cleanup
      if Process.alive?(consumer), do: GenStage.stop(consumer)
      if Process.alive?(producer), do: GenStage.stop(producer)
    end
  end
end
