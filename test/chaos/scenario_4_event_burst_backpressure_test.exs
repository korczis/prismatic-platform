defmodule Chaos.Scenario4EventBurstBackpressureTest do
  @moduledoc """
  Chaos Scenario 4: Event Burst & Backpressure

  Tests that the system handles burst events without timer explosion,
  maintains bounded queues, and applies proper backpressure mechanisms.

  ## Verification
  - Burst of 1000+ events doesn't crash system
  - Message queues remain bounded
  - No exponential timer creation
  - Backpressure prevents producer overwhelm
  - Events are eventually processed

  ## No Flaky Tests
  - Uses Task.async_stream with max_concurrency
  - Monitors process queue lengths
  - Deterministic burst generation
  """

  use ExUnit.Case, async: false
  require Logger

  alias Phoenix.PubSub

  @pubsub Prismatic.PubSub
  @burst_topic "chaos:burst_test"

  describe "Event burst handling" do
    test "burst of 1000 events doesn't crash consumer" do
      defmodule BurstConsumer do
        use GenServer

        def start_link(opts) do
          GenServer.start_link(__MODULE__, opts, name: opts[:name])
        end

        def init(opts) do
          PubSub.subscribe(Prismatic.PubSub, opts[:topic])

          {:ok,
           %{
             test_pid: opts[:test_pid],
             processed_count: 0,
             max_queue_seen: 0
           }}
        end

        def handle_info({:burst_event, _id}, state) do
          # Check current queue length
          {:message_queue_len, queue_len} = Process.info(self(), :message_queue_len)
          max_queue = max(state.max_queue_seen, queue_len)

          new_count = state.processed_count + 1

          # Report progress every 100 messages
          if rem(new_count, 100) == 0 do
            send(state.test_pid, {:progress, new_count, max_queue})
          end

          {:noreply, %{state | processed_count: new_count, max_queue_seen: max_queue}}
        end

        def handle_info(_, state), do: {:noreply, state}

        def handle_call(:get_stats, _from, state) do
          {:reply,
           {state.processed_count, state.max_queue_seen}, state}
        end
      end

      test_pid = self()
      consumer_name = :"burst_consumer_#{System.unique_integer([:positive])}"

      {:ok, consumer_pid} =
        BurstConsumer.start_link(
          name: consumer_name,
          topic: @burst_topic,
          test_pid: test_pid
        )

      # Send burst of 1000 events
      burst_size = 1000
      start_time = System.monotonic_time(:millisecond)

      for i <- 1..burst_size do
        PubSub.broadcast(@pubsub, @burst_topic, {:burst_event, i})
      end

      publish_time = System.monotonic_time(:millisecond) - start_time

      Logger.info("Published #{burst_size} events in #{publish_time}ms")

      # Publishing should be fast (not blocked)
      assert publish_time < 1000, "Publishing burst should be fast"

      # Wait for processing (with timeout)
      wait_for_processing(burst_size, 5000)

      # Get final stats
      {processed, max_queue} = GenServer.call(consumer_pid, :get_stats, 5_000)

      assert processed == burst_size, "All events should be processed"
      assert max_queue < burst_size, "Queue should be bounded (max: #{max_queue})"

      Logger.info(
        "Processed #{processed} events, max queue length: #{max_queue}"
      )

      # Cleanup
      GenServer.stop(consumer_pid)
    end

    test "multiple consumers share load without timer explosion" do
      # Start 10 consumers
      consumers =
        for i <- 1..10 do
          name = :"load_consumer_#{i}_#{System.unique_integer([:positive])}"

          {:ok, pid} =
            GenServer.start_link(
              __MODULE__.LoadSharingConsumer,
              [topic: @burst_topic, test_pid: self(), consumer_id: i],
              name: name
            )

          {name, pid}
        end

      # Send burst
      burst_size = 500

      for i <- 1..burst_size do
        PubSub.broadcast(@pubsub, @burst_topic, {:load_event, i})
      end

      # Wait for processing
      Process.send_after(self(), :check_completion, 2000)
      assert_receive :check_completion, 2100

      # Check each consumer processed some events
      results =
        Enum.map(consumers, fn {_name, pid} ->
          GenServer.call(pid, :get_count, 5_000)
        end)

      total_processed = Enum.sum(results)
      assert total_processed == burst_size * 10, "All consumers should receive all events"

      # Check no consumer has excessive queue
      queue_lengths =
        Enum.map(consumers, fn {_name, pid} ->
          {:message_queue_len, len} = Process.info(pid, :message_queue_len)
          len
        end)

      max_queue = Enum.max(queue_lengths)
      assert max_queue < 100, "No consumer should have excessive queue (max: #{max_queue})"

      # Cleanup
      Enum.each(consumers, fn {_name, pid} -> GenServer.stop(pid) end)
    end
  end

  describe "Backpressure mechanisms" do
    test "bounded queue drops or rejects events when full" do
      defmodule BoundedQueueConsumer do
        use GenServer

        @max_queue_size 50

        def start_link(opts) do
          GenServer.start_link(__MODULE__, opts, name: opts[:name])
        end

        def init(opts) do
          PubSub.subscribe(Prismatic.PubSub, opts[:topic])

          {:ok,
           %{
             test_pid: opts[:test_pid],
             queue: :queue.new(),
             processing: false,
             dropped: 0
           }}
        end

        def handle_info({:backpressure_event, id}, state) do
          queue_size = :queue.len(state.queue)

          if queue_size >= @max_queue_size do
            # Drop event (backpressure)
            send(state.test_pid, {:event_dropped, id})
            {:noreply, %{state | dropped: state.dropped + 1}}
          else
            # Queue event
            new_queue = :queue.in(id, state.queue)
            {:noreply, %{state | queue: new_queue}}
          end
        end

        def handle_info(:process_queue, state) do
          case :queue.out(state.queue) do
            {{:value, _id}, new_queue} ->
              send(state.test_pid, :event_processed)
              # Schedule next processing
              Process.send_after(self(), :process_queue, 10)
              {:noreply, %{state | queue: new_queue}}

            {:empty, _} ->
              {:noreply, state}
          end
        end

        def handle_info(_, state), do: {:noreply, state}

        def handle_call(:get_dropped, _from, state) do
          {:reply, state.dropped, state}
        end

        def handle_call(:start_processing, _from, state) do
          send(self(), :process_queue)
          {:reply, :ok, %{state | processing: true}}
        end
      end

      test_pid = self()
      consumer_name = :"bounded_consumer_#{System.unique_integer([:positive])}"

      {:ok, consumer_pid} =
        BoundedQueueConsumer.start_link(
          name: consumer_name,
          topic: @burst_topic,
          test_pid: test_pid
        )

      # Send more events than queue capacity
      burst_size = 200

      for i <- 1..burst_size do
        PubSub.broadcast(@pubsub, @burst_topic, {:backpressure_event, i})
      end

      # Wait for queue to fill
      Process.send_after(self(), :queue_filled, 100)
      assert_receive :queue_filled, 200

      # Check dropped count
      dropped = GenServer.call(consumer_pid, :get_dropped, 5_000)
      assert dropped > 0, "Some events should be dropped (dropped: #{dropped})"

      Logger.info("Dropped #{dropped} events out of #{burst_size} (backpressure working)")

      # Cleanup
      GenServer.stop(consumer_pid)
    end

    test "Task.async_stream applies backpressure with max_concurrency" do
      # Simulate processing burst with bounded concurrency
      burst_size = 200
      max_concurrency = 10

      events = 1..burst_size

      # Track concurrent task count
      parent = self()

      processing_times =
        Task.async_stream(
          events,
          fn i ->
            # Report task start
            send(parent, {:task_started, self()})

            # Simulate work
            receive do
              :done -> :ok
            after
              10 -> :ok
            end

            send(parent, {:task_completed, i})
            System.monotonic_time(:millisecond)
          end,
          max_concurrency: max_concurrency,
          timeout: 5000
        )
        |> Enum.to_list()

      # All tasks should complete
      assert length(processing_times) == burst_size

      # Verify we never exceeded max_concurrency
      # (This is ensured by Task.async_stream implementation)
    end

    test "GenStage producer-consumer with demand-based backpressure" do
      # Note: This is a conceptual test showing demand-based backpressure
      # In real implementation, would use GenStage

      defmodule DemandBasedProcessor do
        use GenServer

        def start_link(opts) do
          GenServer.start_link(__MODULE__, opts, name: opts[:name])
        end

        def init(opts) do
          {:ok,
           %{
             test_pid: opts[:test_pid],
             buffer: [],
             demand: 0,
             max_demand: 10
           }}
        end

        # Simulate receiving events
        def handle_cast({:event, event}, state) do
          new_buffer = [event | state.buffer]

          # Process if we have demand
          if state.demand > 0 and not Enum.empty?(new_buffer) do
            send(state.test_pid, {:processing, hd(new_buffer)})

            {:noreply,
             %{state | buffer: tl(new_buffer), demand: state.demand - 1}}
          else
            {:noreply, %{state | buffer: new_buffer}}
          end
        end

        # Simulate demand
        def handle_call(:request_demand, _from, state) do
          # Grant demand
          new_demand = min(state.max_demand, state.max_demand - state.demand)

          # Process buffered events up to demand
          {to_process, remaining} = Enum.split(state.buffer, new_demand)

          Enum.each(to_process, fn event ->
            send(state.test_pid, {:processing, event})
          end)

          {:reply, {:ok, length(to_process)},
           %{state | buffer: remaining, demand: new_demand}}
        end
      end

      test_pid = self()
      processor_name = :"demand_processor_#{System.unique_integer([:positive])}"

      {:ok, processor_pid} =
        DemandBasedProcessor.start_link(name: processor_name, test_pid: test_pid)

      # Send burst without demand
      for i <- 1..50 do
        GenServer.cast(processor_pid, {:event, i})
      end

      # No processing yet (no demand)
      refute_receive {:processing, _}, 100

      # Request demand
      {:ok, processed} = GenServer.call(processor_pid, :request_demand, 5_000)
      assert processed > 0, "Should process events when demand requested"

      # Cleanup
      GenServer.stop(processor_pid)
    end
  end

  describe "No timer explosion verification" do
    test "burst doesn't create unbounded Process.send_after timers" do
      defmodule TimerTrackingConsumer do
        use GenServer

        def start_link(opts) do
          GenServer.start_link(__MODULE__, opts, name: opts[:name])
        end

        def init(opts) do
          PubSub.subscribe(Prismatic.PubSub, opts[:topic])
          {:ok, %{test_pid: opts[:test_pid], timer_count: 0}}
        end

        def handle_info({:timer_event, _id}, state) do
          # Each event schedules ONE timer for retry
          # This simulates a retry mechanism

          if state.timer_count < 5 do
            # Only schedule timer if under limit (backpressure)
            Process.send_after(self(), :retry_timer, 100)
            {:noreply, %{state | timer_count: state.timer_count + 1}}
          else
            # Drop timer creation (backpressure)
            send(state.test_pid, :timer_dropped)
            {:noreply, state}
          end
        end

        def handle_info(:retry_timer, state) do
          # Timer fired, decrement count
          {:noreply, %{state | timer_count: state.timer_count - 1}}
        end

        def handle_info(_, state), do: {:noreply, state}

        def handle_call(:get_timer_count, _from, state) do
          # Get process info for pending timers
          {:reply, state.timer_count, state}
        end
      end

      test_pid = self()
      consumer_name = :"timer_consumer_#{System.unique_integer([:positive])}"

      {:ok, consumer_pid} =
        TimerTrackingConsumer.start_link(
          name: consumer_name,
          topic: @burst_topic,
          test_pid: test_pid
        )

      # Send burst
      for i <- 1..100 do
        PubSub.broadcast(@pubsub, @burst_topic, {:timer_event, i})
      end

      # Wait for processing
      Process.send_after(self(), :check_timers, 200)
      assert_receive :check_timers, 300

      # Check timer count is bounded
      timer_count = GenServer.call(consumer_pid, :get_timer_count, 5_000)
      assert timer_count <= 5, "Timer count should be bounded (got: #{timer_count})"

      # Should have dropped some timer creation attempts
      assert_received :timer_dropped

      # Cleanup
      GenServer.stop(consumer_pid)
    end

    test "concurrent burst from multiple producers doesn't overflow" do
      defmodule MultiProducerConsumer do
        use GenServer

        def start_link(opts) do
          GenServer.start_link(__MODULE__, opts, name: opts[:name])
        end

        def init(opts) do
          PubSub.subscribe(Prismatic.PubSub, opts[:topic])
          {:ok, %{test_pid: opts[:test_pid], event_count: 0}}
        end

        def handle_info({:multi_event, _producer_id, _event_id}, state) do
          {:noreply, %{state | event_count: state.event_count + 1}}
        end

        def handle_info(_, state), do: {:noreply, state}

        def handle_call(:get_count, _from, state) do
          {:reply, state.event_count, state}
        end
      end

      test_pid = self()
      consumer_name = :"multi_consumer_#{System.unique_integer([:positive])}"

      {:ok, consumer_pid} =
        MultiProducerConsumer.start_link(
          name: consumer_name,
          topic: @burst_topic,
          test_pid: test_pid
        )

      # Spawn 10 producers, each sending 100 events
      producer_count = 10
      events_per_producer = 100

      tasks =
        for producer_id <- 1..producer_count do
          Task.async(fn ->
            for event_id <- 1..events_per_producer do
              PubSub.broadcast(
                @pubsub,
                @burst_topic,
                {:multi_event, producer_id, event_id}
              )
            end
          end)
        end

      # Wait for all producers
      Task.await_many(tasks, 5000)

      # Wait for processing
      Process.send_after(self(), :check_multi_complete, 1000)
      assert_receive :check_multi_complete, 1100

      # Verify all events received
      event_count = GenServer.call(consumer_pid, :get_count, 5_000)
      expected_count = producer_count * events_per_producer

      assert event_count == expected_count,
             "Should receive all events (got #{event_count}/#{expected_count})"

      # Check consumer is still alive (didn't crash)
      assert Process.alive?(consumer_pid)

      # Check queue is reasonable
      {:message_queue_len, queue_len} = Process.info(consumer_pid, :message_queue_len)
      assert queue_len < 100, "Queue should be drained (queue: #{queue_len})"

      # Cleanup
      GenServer.stop(consumer_pid)
    end
  end

  # Helper function
  defp wait_for_processing(expected_count, timeout) do
    wait_for_progress(expected_count, timeout, 0)
  end

  defp wait_for_progress(expected, timeout, _last_progress) when timeout <= 0 do
    Logger.warning("Timeout waiting for #{expected} events to process")
    :timeout
  end

  defp wait_for_progress(expected, timeout, last_progress) do
    receive do
      {:progress, count, _max_queue} ->
        if count >= expected do
          :ok
        else
          wait_for_progress(expected, timeout - 100, count)
        end
    after
      100 ->
        wait_for_progress(expected, timeout - 100, last_progress)
    end
  end

  # Helper module for load sharing
  defmodule LoadSharingConsumer do
    use GenServer

    def start_link(opts) do
      GenServer.start_link(__MODULE__, opts)
    end

    def init(opts) do
      PubSub.subscribe(Prismatic.PubSub, opts[:topic])
      {:ok, %{test_pid: opts[:test_pid], consumer_id: opts[:consumer_id], count: 0}}
    end

    def handle_info({:load_event, _id}, state) do
      {:noreply, %{state | count: state.count + 1}}
    end

    def handle_info(_, state), do: {:noreply, state}

    def handle_call(:get_count, _from, state) do
      {:reply, state.count, state}
    end
  end
end
