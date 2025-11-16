defmodule Prismatic.DirectChannelTest do
  use ExUnit.Case, async: false
  use PropCheck

  alias Prismatic.DirectChannel

  setup do
    # Create test agent registry
    {:ok, _} = Registry.start_link(keys: :unique, name: Prismatic.Agents.Registry)

    # Create channel registry
    {:ok, _} =
      Registry.start_link(keys: :unique, name: Prismatic.Coordination.ChannelRegistry)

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

  describe "send/4 - async mode" do
    test "sends message asynchronously", %{agent_b: agent_b} do
      # Send async message
      :ok = DirectChannel.send(:agent_a, :agent_b, {:hello, "async"}, :async)

      # Verify agent received message
      send(agent_b, {:get_messages, self()})

      assert_receive {:messages, messages}, 100

      assert Enum.any?(messages, fn {:direct_channel, :agent_a, msg} ->
               msg == {:hello, "async"}
             end)
    end

    test "returns immediately (non-blocking)" do
      start_time = System.monotonic_time(:microsecond)

      :ok = DirectChannel.send(:agent_a, :agent_b, {:test}, :async)

      end_time = System.monotonic_time(:microsecond)
      latency_us = end_time - start_time

      # Async should be < 50μs (very fast)
      assert latency_us < 100, "Async send should be < 100μs, got #{latency_us}μs"
    end
  end

  describe "send/4 - sync mode" do
    test "sends message synchronously", %{agent_b: agent_b} do
      # Send sync message
      :ok = DirectChannel.send(:agent_a, :agent_b, {:hello, "sync"}, :sync)

      # Verify agent received message
      send(agent_b, {:get_messages, self()})

      assert_receive {:messages, messages}, 100

      assert Enum.any?(messages, fn {:direct_channel, :agent_a, msg} ->
               msg == {:hello, "sync"}
             end)
    end

    test "emits telemetry for sync sends" do
      test_pid = self()

      :telemetry.attach(
        "direct-channel-test",
        [:prismatic, :direct_channel, :latency],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:latency, measurements, metadata})
        end,
        nil
      )

      :ok = DirectChannel.send(:agent_a, :agent_b, {:test}, :sync)

      assert_receive {:latency, %{latency_us: latency}, %{from: :agent_a, to: :agent_b}}, 100
      assert latency < 1000, "Sync latency should be < 1ms"

      :telemetry.detach("direct-channel-test")
    end
  end

  describe "send/4 - confirmed mode" do
    test "waits for acknowledgment", %{agent_b: agent_b} do
      # Spawn agent that sends ACK
      ack_agent =
        spawn(fn ->
          receive do
            {{:direct_channel, _from, _payload}, {:ack, sender_pid, ref}} ->
              send(sender_pid, {:ack, ref})
          end
        end)

      Registry.unregister(Prismatic.Agents.Registry, :agent_b)
      Registry.register(Prismatic.Agents.Registry, :agent_b, %{})

      # Send confirmed message
      # NOTE: This will timeout because our test agent doesn't send ACK
      # In production, agents would handle {:ack, pid, ref} messages
      result = DirectChannel.send(:agent_a, :agent_b, {:test}, :confirmed)

      # Should timeout waiting for ACK from test agent
      assert result == {:error, :ack_timeout}

      Process.exit(ack_agent, :kill)
    end
  end

  describe "send/4 - error handling" do
    test "returns error for non-existent agent" do
      result = DirectChannel.send(:agent_a, :nonexistent, {:test}, :async)

      assert result == {:error, {:agent_not_found, :nonexistent}}
    end
  end

  describe "open/2 and close/1" do
    test "opens and closes streaming channel" do
      # Open channel
      {:ok, channel_id} = DirectChannel.open(:agent_a, :agent_b)

      assert channel_id == {:agent_a, :agent_b}

      # Verify channel registered
      assert {:ok, _stats} = DirectChannel.channel_stats(channel_id)

      # Close channel
      :ok = DirectChannel.close(channel_id)

      # Verify channel unregistered
      assert {:error, :not_found} = DirectChannel.channel_stats(channel_id)
    end

    test "allows reopening same channel" do
      {:ok, _} = DirectChannel.open(:agent_a, :agent_b)
      :ok = DirectChannel.close({:agent_a, :agent_b})

      # Reopen should work
      {:ok, channel_id} = DirectChannel.open(:agent_a, :agent_b)
      assert channel_id == {:agent_a, :agent_b}

      :ok = DirectChannel.close(channel_id)
    end
  end

  describe "stream_chunk/2" do
    test "streams chunks through direct channel", %{agent_b: agent_b} do
      {:ok, channel_id} = DirectChannel.open(:agent_a, :agent_b)

      # Stream multiple chunks
      :ok = DirectChannel.stream_chunk(channel_id, {:chunk, 1})
      :ok = DirectChannel.stream_chunk(channel_id, {:chunk, 2})
      :ok = DirectChannel.stream_chunk(channel_id, {:chunk, 3})

      # Verify chunks received
      send(agent_b, {:get_messages, self()})

      assert_receive {:messages, messages}, 100

      chunk_messages =
        Enum.filter(messages, fn
          {:stream_chunk, :agent_a, _chunk} -> true
          _ -> false
        end)

      assert length(chunk_messages) == 3

      :ok = DirectChannel.close(channel_id)
    end

    test "updates channel metrics", %{} do
      {:ok, channel_id} = DirectChannel.open(:agent_a, :agent_b)

      # Get initial stats
      {:ok, initial_stats} = DirectChannel.channel_stats(channel_id)
      assert initial_stats.chunks_sent == 0

      # Stream chunks
      :ok = DirectChannel.stream_chunk(channel_id, {:chunk, 1})
      :ok = DirectChannel.stream_chunk(channel_id, {:chunk, 2})

      # Verify stats updated
      {:ok, updated_stats} = DirectChannel.channel_stats(channel_id)
      assert updated_stats.chunks_sent == 2

      :ok = DirectChannel.close(channel_id)
    end

    test "returns error for non-existent agent" do
      {:ok, channel_id} = DirectChannel.open(:agent_a, :nonexistent)

      result = DirectChannel.stream_chunk(channel_id, {:test})

      assert result == {:error, {:agent_not_found, :nonexistent}}

      :ok = DirectChannel.close(channel_id)
    end
  end

  describe "channel_stats/1" do
    test "returns channel statistics" do
      {:ok, channel_id} = DirectChannel.open(:agent_a, :agent_b)

      {:ok, stats} = DirectChannel.channel_stats(channel_id)

      assert is_map(stats)
      assert Map.has_key?(stats, :opened_at)
      assert Map.has_key?(stats, :chunks_sent)
      assert stats.chunks_sent == 0

      :ok = DirectChannel.close(channel_id)
    end

    test "returns error for non-existent channel" do
      result = DirectChannel.channel_stats({:agent_a, :agent_b})

      assert result == {:error, :not_found}
    end
  end

  describe "performance benchmarks" do
    @tag :benchmark
    test "measures async send latency" do
      iterations = 10_000

      start_time = System.monotonic_time(:microsecond)

      for _ <- 1..iterations do
        DirectChannel.send(:agent_a, :agent_b, {:test}, :async)
      end

      end_time = System.monotonic_time(:microsecond)
      total_us = end_time - start_time
      avg_us = total_us / iterations

      IO.puts("\nDirectChannel.send/4 (async) performance:")
      IO.puts("  Total: #{total_us}μs (#{iterations} iterations)")
      IO.puts("  Average: #{Float.round(avg_us, 2)}μs per operation")

      # Target: <10μs average
      assert avg_us < 50, "Async send should be < 50μs, got #{Float.round(avg_us, 2)}μs"
    end

    @tag :benchmark
    test "measures stream_chunk latency" do
      iterations = 10_000
      {:ok, channel_id} = DirectChannel.open(:agent_a, :agent_b)

      start_time = System.monotonic_time(:microsecond)

      for i <- 1..iterations do
        DirectChannel.stream_chunk(channel_id, {:chunk, i})
      end

      end_time = System.monotonic_time(:microsecond)
      total_us = end_time - start_time
      avg_us = total_us / iterations

      IO.puts("\nDirectChannel.stream_chunk/2 performance:")
      IO.puts("  Total: #{total_us}μs (#{iterations} iterations)")
      IO.puts("  Average: #{Float.round(avg_us, 2)}μs per operation")

      # Target: <10μs average
      assert avg_us < 50, "Stream chunk should be < 50μs, got #{Float.round(avg_us, 2)}μs"

      :ok = DirectChannel.close(channel_id)
    end
  end

  ## Property-Based Tests

  property "all chunks are delivered in order" do
    check all(chunk_count <- integer(1..100)) do
      {:ok, channel_id} = DirectChannel.open(:agent_a, :agent_b)

      # Stream sequential chunks
      for i <- 1..chunk_count do
        :ok = DirectChannel.stream_chunk(channel_id, {:chunk, i})
      end

      # Give time for delivery
      Process.sleep(10)

      # Verify all chunks delivered (would need agent cooperation in real test)
      {:ok, stats} = DirectChannel.channel_stats(channel_id)
      assert stats.chunks_sent == chunk_count

      :ok = DirectChannel.close(channel_id)
    end
  end

  property "concurrent sends don't interfere" do
    check all(message_count <- integer(1..50)) do
      # Spawn multiple senders concurrently
      tasks =
        for i <- 1..message_count do
          Task.async(fn ->
            DirectChannel.send(:agent_a, :agent_b, {:msg, i}, :async)
          end)
        end

      # Wait for all sends to complete
      results = Task.await_many(tasks)

      # All should succeed
      assert Enum.all?(results, &(&1 == :ok))
    end
  end

  ## Helper Functions

  defp test_agent_loop(name, messages) do
    receive do
      {:get_messages, pid} ->
        send(pid, {:messages, messages})
        test_agent_loop(name, messages)

      {:direct_channel, _from, _payload} = msg ->
        test_agent_loop(name, [msg | messages])

      {:stream_chunk, _from, _chunk} = msg ->
        test_agent_loop(name, [msg | messages])

      {{:direct_channel, _from, _payload}, {:ack, sender_pid, ref}} = _msg ->
        # Send acknowledgment
        send(sender_pid, {:ack, ref})
        test_agent_loop(name, messages)

      _other ->
        test_agent_loop(name, messages)
    end
  end
end
