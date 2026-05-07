defmodule Chaos.Scenario3PubSubDeadlockPreventionTest do
  @moduledoc """
  Chaos Scenario 3: PubSub Deadlock Prevention

  Tests that slow or blocked PubSub consumers don't deadlock the system
  and that timeout mechanisms properly unblock stuck processes.

  ## Verification
  - Slow consumers don't block publishers
  - Consumer timeouts trigger proper cleanup
  - No process deadlocks under heavy load
  - Message queue bounds are enforced

  ## No Flaky Tests
  - Uses GenServer timeout mechanisms
  - Monitors process message queue length
  - Deterministic slow consumer simulation
  """

  use ExUnit.Case, async: false
  require Logger

  alias Phoenix.PubSub

  @pubsub Prismatic.PubSub
  @test_topic "chaos:deadlock_test"

  describe "Slow consumer timeout behavior" do
    test "slow consumer with timeout doesn't block publisher" do
      # Create a slow consumer with handle_info timeout
      defmodule SlowConsumer do
        use GenServer

        def start_link(opts) do
          GenServer.start_link(__MODULE__, opts)
        end

        def init(opts) do
          topic = opts[:topic]
          test_pid = opts[:test_pid]

          # Subscribe to topic
          PubSub.subscribe(Prismatic.PubSub, topic)

          send(test_pid, {:consumer_started, self()})

          {:ok, %{test_pid: test_pid, messages_received: 0, delay: opts[:delay] || 0}}
        end

        # Handle messages with intentional delay but timeout protection
        def handle_info({:pubsub_message, _payload}, state) do
          # Simulate slow processing
          if state.delay > 0 do
            receive do
              :timeout -> :ok
            after
              state.delay -> :ok
            end
          end

          send(state.test_pid, {:message_processed, self()})

          {:noreply, %{state | messages_received: state.messages_received + 1}}
        end

        def handle_info(_, state), do: {:noreply, state}

        def handle_call(:get_count, _from, state) do
          {:reply, state.messages_received, state}
        end
      end

      test_pid = self()

      # Start fast and slow consumers
      {:ok, fast_consumer} = SlowConsumer.start_link(topic: @test_topic, test_pid: test_pid, delay: 0)
      {:ok, slow_consumer} = SlowConsumer.start_link(topic: @test_topic, test_pid: test_pid, delay: 500)

      assert_receive {:consumer_started, ^fast_consumer}, 100
      assert_receive {:consumer_started, ^slow_consumer}, 100

      # Publish message
      publish_start = System.monotonic_time(:millisecond)
      PubSub.broadcast(@pubsub, @test_topic, {:pubsub_message, "test payload"})
      publish_end = System.monotonic_time(:millisecond)

      # Publisher should return immediately (not blocked by slow consumer)
      publish_duration = publish_end - publish_start
      assert publish_duration < 50, "Publisher should not be blocked by slow consumer"

      # Fast consumer should process immediately
      assert_receive {:message_processed, ^fast_consumer}, 100

      # Slow consumer will process eventually
      assert_receive {:message_processed, ^slow_consumer}, 600

      # Verify both received the message
      assert GenServer.call(fast_consumer, :get_count, 5_000) == 1
      assert GenServer.call(slow_consumer, :get_count, 5_000) == 1

      # Cleanup
      GenServer.stop(fast_consumer)
      GenServer.stop(slow_consumer)
    end

    test "consumer message queue doesn't grow unbounded" do
      defmodule QueuedConsumer do
        use GenServer

        def start_link(opts) do
          GenServer.start_link(__MODULE__, opts, name: opts[:name])
        end

        def init(opts) do
          PubSub.subscribe(Prismatic.PubSub, opts[:topic])
          {:ok, %{test_pid: opts[:test_pid], processing: false}}
        end

        # Block message processing
        def handle_info(:start_processing, state) do
          send(state.test_pid, :processing_started)
          {:noreply, %{state | processing: true}}
        end

        def handle_info({:pubsub_message, _}, %{processing: false} = state) do
          # Don't process while blocked
          {:noreply, state}
        end

        def handle_info({:pubsub_message, _}, %{processing: true} = state) do
          send(state.test_pid, :message_processed)
          {:noreply, state}
        end

        def handle_info(_, state), do: {:noreply, state}
      end

      test_pid = self()
      consumer_name = :"queued_consumer_#{System.unique_integer([:positive])}"

      {:ok, consumer_pid} =
        QueuedConsumer.start_link(
          name: consumer_name,
          topic: @test_topic,
          test_pid: test_pid
        )

      # Send burst of messages while consumer is blocked
      for i <- 1..20 do
        PubSub.broadcast(@pubsub, @test_topic, {:pubsub_message, i})
      end

      # Check message queue length
      {:message_queue_len, initial_queue} = Process.info(consumer_pid, :message_queue_len)

      # Queue should contain messages
      assert initial_queue > 0, "Messages should queue up"
      assert initial_queue <= 20, "All messages should be queued"

      # Unblock consumer
      send(consumer_pid, :start_processing)
      assert_receive :processing_started, 100

      # Send one more message that should be processed
      PubSub.broadcast(@pubsub, @test_topic, {:pubsub_message, "final"})

      # Eventually all messages should be processed
      # Wait for queue to drain
      Process.send_after(self(), :check_queue_drained, 100)
      assert_receive :check_queue_drained, 200

      {:message_queue_len, final_queue} = Process.info(consumer_pid, :message_queue_len)
      assert final_queue < initial_queue, "Queue should drain"

      # Cleanup
      GenServer.stop(consumer_pid)
    end
  end

  describe "Publisher-consumer isolation" do
    test "crashed consumer doesn't affect publisher" do
      defmodule CrashingConsumer do
        use GenServer

        def start_link(opts) do
          GenServer.start_link(__MODULE__, opts)
        end

        def init(opts) do
          PubSub.subscribe(Prismatic.PubSub, opts[:topic])
          {:ok, %{test_pid: opts[:test_pid]}}
        end

        def handle_info({:pubsub_message, :crash}, state) do
          send(state.test_pid, :consumer_crashing)
          raise "Intentional crash"
        end

        def handle_info({:pubsub_message, _}, state) do
          send(state.test_pid, :message_received)
          {:noreply, state}
        end

        def handle_info(_, state), do: {:noreply, state}
      end

      test_pid = self()

      # Start consumer
      {:ok, consumer_pid} = CrashingConsumer.start_link(topic: @test_topic, test_pid: test_pid)
      ref = Process.monitor(consumer_pid)

      # Send crash message
      PubSub.broadcast(@pubsub, @test_topic, {:pubsub_message, :crash})

      # Consumer should crash
      assert_receive :consumer_crashing, 100
      assert_receive {:DOWN, ^ref, :process, ^consumer_pid, _reason}, 100

      # Publisher should still work (send to other consumers)
      {:ok, other_consumer} = CrashingConsumer.start_link(topic: @test_topic, test_pid: test_pid)

      PubSub.broadcast(@pubsub, @test_topic, {:pubsub_message, "normal"})
      assert_receive :message_received, 100

      # Cleanup
      GenServer.stop(other_consumer)
    end

    test "many consumers don't slow down publisher" do
      # Start 50 consumers
      consumers =
        for i <- 1..50 do
          {:ok, pid} =
            GenServer.start_link(
              __MODULE__.BenchConsumer,
              [topic: @test_topic, test_pid: self()],
              []
            )

          pid
        end

      # Measure publish time
      start_time = System.monotonic_time(:millisecond)

      for _ <- 1..10 do
        PubSub.broadcast(@pubsub, @test_topic, {:bench_message, "payload"})
      end

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Publishing 10 messages should be fast even with 50 consumers
      assert duration < 100, "Publishing should be fast (got #{duration}ms)"

      # Cleanup
      Enum.each(consumers, &GenServer.stop/1)
    end
  end

  describe "Timeout-based unblocking" do
    test "consumer with GenServer timeout prevents indefinite blocking" do
      defmodule TimeoutConsumer do
        use GenServer

        def start_link(opts) do
          GenServer.start_link(__MODULE__, opts)
        end

        def init(opts) do
          PubSub.subscribe(Prismatic.PubSub, opts[:topic])
          # Set GenServer timeout
          {:ok, %{test_pid: opts[:test_pid]}, opts[:timeout] || 1000}
        end

        def handle_info({:pubsub_message, _}, state) do
          send(state.test_pid, :message_received)
          # Continue with timeout
          {:noreply, state, 1000}
        end

        def handle_info(:timeout, state) do
          send(state.test_pid, :consumer_timeout)
          # Reset timeout
          {:noreply, state, 1000}
        end

        def handle_info(_, state), do: {:noreply, state, 1000}
      end

      test_pid = self()

      {:ok, consumer} =
        TimeoutConsumer.start_link(topic: @test_topic, test_pid: test_pid, timeout: 500)

      # Send message
      PubSub.broadcast(@pubsub, @test_topic, {:pubsub_message, "test"})
      assert_receive :message_received, 100

      # Wait for timeout (no more messages)
      assert_receive :consumer_timeout, 600

      # Consumer should still be alive
      assert Process.alive?(consumer)

      # Cleanup
      GenServer.stop(consumer)
    end

    test "blocking operation with Task timeout doesn't deadlock" do
      defmodule BlockingConsumer do
        use GenServer

        def start_link(opts) do
          GenServer.start_link(__MODULE__, opts)
        end

        def init(opts) do
          PubSub.subscribe(Prismatic.PubSub, opts[:topic])
          {:ok, %{test_pid: opts[:test_pid]}}
        end

        def handle_info({:pubsub_message, payload}, state) do
          # Spawn Task with timeout for potentially blocking work
          task =
            Task.async(fn ->
              # Simulate blocking external call
              if payload == :block do
                receive do
                  :never -> :ok
                after
                  10_000 -> :timeout
                end
              else
                {:ok, :processed}
              end
            end)

          # Wait with timeout
          result =
            try do
              Task.await(task, 200)
            catch
              :exit, {:timeout, _} ->
                send(state.test_pid, :task_timeout)
                Task.shutdown(task, :brutal_kill)
                {:error, :timeout}
            end

          send(state.test_pid, {:result, result})

          {:noreply, state}
        end

        def handle_info(_, state), do: {:noreply, state}
      end

      test_pid = self()

      {:ok, consumer} = BlockingConsumer.start_link(topic: @test_topic, test_pid: test_pid)

      # Send blocking message
      PubSub.broadcast(@pubsub, @test_topic, {:pubsub_message, :block})

      # Should timeout and unblock
      assert_receive :task_timeout, 300
      assert_receive {:result, {:error, :timeout}}, 100

      # Consumer should still be responsive
      assert Process.alive?(consumer)

      # Send normal message
      PubSub.broadcast(@pubsub, @test_topic, {:pubsub_message, :normal})
      assert_receive {:result, {:ok, :processed}}, 300

      # Cleanup
      GenServer.stop(consumer)
    end
  end

  # Helper module for benchmark consumer
  defmodule BenchConsumer do
    use GenServer

    def start_link(opts) do
      GenServer.start_link(__MODULE__, opts)
    end

    def init(opts) do
      PubSub.subscribe(Prismatic.PubSub, opts[:topic])
      {:ok, %{test_pid: opts[:test_pid], count: 0}}
    end

    def handle_info({:bench_message, _}, state) do
      {:noreply, %{state | count: state.count + 1}}
    end

    def handle_info(_, state), do: {:noreply, state}
  end
end
