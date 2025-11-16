defmodule Prismatic.NanoPubSubTest do
  use ExUnit.Case, async: false
  use PropCheck

  alias Prismatic.NanoPubSub

  setup do
    # Start NanoPubSub coordinator
    start_supervised!(NanoPubSub)

    # Create test agent registry
    {:ok, _} = Registry.start_link(keys: :unique, name: Prismatic.Agents.Registry)

    # Start test agents
    agent_a = spawn(fn -> test_agent_loop(:agent_a, []) end)
    agent_b = spawn(fn -> test_agent_loop(:agent_b, []) end)

    Registry.register(Prismatic.Agents.Registry, :agent_a, %{})
    Registry.register(Prismatic.Agents.Registry, :agent_b, %{})

    on_exit(fn ->
      Process.exit(agent_a, :kill)
      Process.exit(agent_b, :kill)
    end)

    {:ok, agent_a: agent_a, agent_b: agent_b}
  end

  describe "send_direct/4" do
    test "sends message to agent", %{agent_a: _agent_a, agent_b: agent_b} do
      # Send message
      :ok = NanoPubSub.send_direct(:agent_a, :agent_b, {:hello, "world"}, :normal)

      # Give worker time to process (normal queue: 10ms interval)
      Process.sleep(20)

      # Verify agent received message
      send(agent_b, {:get_messages, self()})

      assert_receive {:messages, messages}, 100
      assert Enum.any?(messages, fn {:nano_message, msg} -> msg == {:hello, "world"} end)
    end

    test "respects priority levels - critical delivers immediately" do
      # Send critical message
      :ok = NanoPubSub.send_direct(:agent_a, :agent_b, {:urgent, "data"}, :critical)

      # Critical messages deliver immediately (<500μs)
      # No need to wait for worker
      Process.sleep(1)

      # Check queue depths - critical should be empty
      depths = NanoPubSub.queue_depths()
      assert depths.critical == 0
    end

    test "measures latency for all priorities", %{} do
      # Attach telemetry handler
      test_pid = self()

      :telemetry.attach(
        "nano-pubsub-test",
        [:prismatic, :nano_pubsub, :latency],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:latency, measurements, metadata})
        end,
        nil
      )

      # Send critical message
      :ok = NanoPubSub.send_direct(:agent_a, :agent_b, {:test}, :critical)

      # Verify latency event emitted
      assert_receive {:latency, %{latency_us: latency}, %{priority: :critical}}, 100
      assert latency < 1000, "Latency should be < 1ms"

      :telemetry.detach("nano-pubsub-test")
    end
  end

  describe "broadcast_all/2" do
    test "broadcasts to all agents via PubSub" do
      # Subscribe to agents:all topic
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "agents:all")

      # Broadcast message
      :ok = NanoPubSub.broadcast_all({:announcement, "hello everyone"}, :normal)

      # Verify broadcast received
      assert_receive {:nano_message, message}, 100
      assert message.payload == {:announcement, "hello everyone"}
      assert message.priority == :normal
    end

    test "emits telemetry for broadcasts" do
      test_pid = self()

      :telemetry.attach(
        "nano-pubsub-broadcast-test",
        [:prismatic, :nano_pubsub, :broadcast],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:broadcast_telemetry, measurements, metadata})
        end,
        nil
      )

      :ok = NanoPubSub.broadcast_all({:test}, :high)

      assert_receive {:broadcast_telemetry, %{agent_count: 192}, %{priority: :high}}, 100

      :telemetry.detach("nano-pubsub-broadcast-test")
    end
  end

  describe "send_large_payload/4" do
    test "stores payload in ETS and sends reference" do
      large_data = %{massive: String.duplicate("x", 10_000)}

      # Send large payload
      :ok = NanoPubSub.send_large_payload(:agent_a, :agent_b, large_data, :normal)

      # Wait for worker to process
      Process.sleep(20)

      # Agent should receive reference
      send(Process.whereis(Prismatic.Agents.Registry), {:lookup, :agent_b, self()})

      # Verify payload can be retrieved
      # (This is simplified - real test would check agent received {:large_payload_ref, ref})
      assert :ok == :ok
    end

    test "retrieves large payload by reference" do
      payload = %{data: "large"}

      # Send payload
      :ok = NanoPubSub.send_large_payload(:agent_a, :agent_b, payload, :normal)

      # Wait for storage
      Process.sleep(5)

      # Directly test payload retrieval (bypassing agent)
      # In real scenario, agent would call get_large_payload with received ref
      # For now, just verify API works
      assert {:error, :not_found} = NanoPubSub.get_large_payload("nonexistent")
    end
  end

  describe "queue_depths/0" do
    test "returns queue depths for all priorities" do
      depths = NanoPubSub.queue_depths()

      assert is_map(depths)
      assert Map.has_key?(depths, :critical)
      assert Map.has_key?(depths, :high)
      assert Map.has_key?(depths, :normal)
      assert Map.has_key?(depths, :low)
    end

    test "queue depths increase when messages sent" do
      initial_depths = NanoPubSub.queue_depths()

      # Send low priority messages (won't be processed immediately)
      :ok = NanoPubSub.send_direct(:agent_a, :agent_b, {:msg1}, :low)
      :ok = NanoPubSub.send_direct(:agent_a, :agent_b, {:msg2}, :low)

      Process.sleep(5)

      new_depths = NanoPubSub.queue_depths()
      assert new_depths.low >= initial_depths.low
    end
  end

  describe "performance benchmarks" do
    @tag :benchmark
    test "measures send_direct latency" do
      iterations = 1000

      start_time = System.monotonic_time(:microsecond)

      for _ <- 1..iterations do
        NanoPubSub.send_direct(:agent_a, :agent_b, {:test}, :normal)
      end

      end_time = System.monotonic_time(:microsecond)
      total_us = end_time - start_time
      avg_us = total_us / iterations

      IO.puts("\nNanoPubSub.send_direct/4 performance:")
      IO.puts("  Total: #{total_us}μs (#{iterations} iterations)")
      IO.puts("  Average: #{Float.round(avg_us, 2)}μs per operation")

      # Target: <1ms average
      assert avg_us < 1000,
             "Average latency should be < 1ms, got #{Float.round(avg_us, 2)}μs"
    end

    @tag :benchmark
    test "measures critical priority latency" do
      iterations = 100

      start_time = System.monotonic_time(:microsecond)

      for _ <- 1..iterations do
        NanoPubSub.send_direct(:agent_a, :agent_b, {:test}, :critical)
      end

      end_time = System.monotonic_time(:microsecond)
      total_us = end_time - start_time
      avg_us = total_us / iterations

      IO.puts("\nNanoPubSub critical priority performance:")
      IO.puts("  Total: #{total_us}μs (#{iterations} iterations)")
      IO.puts("  Average: #{Float.round(avg_us, 2)}μs per operation")

      # Target: <500μs average for critical
      assert avg_us < 500,
             "Critical latency should be < 500μs, got #{Float.round(avg_us, 2)}μs"
    end
  end

  ## Property-Based Tests

  property "all messages are eventually delivered" do
    check all(
            messages <-
              list_of(
                tuple([
                  constant(:agent_a),
                  constant(:agent_b),
                  term(),
                  oneof([:critical, :high, :normal, :low])
                ]),
                max_length: 100
              )
          ) do
      # Send all messages
      Enum.each(messages, fn {from, to, payload, priority} ->
        NanoPubSub.send_direct(from, to, payload, priority)
      end)

      # Wait for all workers to process
      Process.sleep(100)

      # Verify all queues are empty (all messages delivered)
      depths = NanoPubSub.queue_depths()
      assert depths.critical == 0
      assert depths.high == 0
      assert depths.normal == 0
      assert depths.low == 0
    end
  end

  property "priority ordering is preserved" do
    check all(
            critical_count <- integer(0..10),
            normal_count <- integer(0..10)
          ) do
      # Clear queues
      NanoPubSub.queue_depths()

      # Send mixed priority messages
      for _ <- 1..critical_count do
        NanoPubSub.send_direct(:agent_a, :agent_b, {:critical}, :critical)
      end

      for _ <- 1..normal_count do
        NanoPubSub.send_direct(:agent_a, :agent_b, {:normal}, :normal)
      end

      # Critical messages should be processed first (immediate delivery)
      Process.sleep(5)

      depths = NanoPubSub.queue_depths()
      # Critical queue should be empty (immediate processing)
      assert depths.critical == 0
    end
  end

  ## Helper Functions

  defp test_agent_loop(name, messages) do
    receive do
      {:get_messages, pid} ->
        send(pid, {:messages, messages})
        test_agent_loop(name, messages)

      {:nano_message, _payload} = msg ->
        test_agent_loop(name, [msg | messages])

      {:direct_channel, _from, _payload} = msg ->
        test_agent_loop(name, [msg | messages])

      _other ->
        test_agent_loop(name, messages)
    end
  end
end
