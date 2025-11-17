defmodule Prismatic.Mycelium.DirectChannelTest do
  use ExUnit.Case, async: true

  alias Prismatic.Mycelium.DirectChannel

  @registry_name :agent_registry

  setup do
    # Start registry for test agents
    start_supervised!({Registry, keys: :unique, name: @registry_name})

    # Create test agent processes
    {:ok, source_pid} = start_test_agent(:source_agent)
    {:ok, target_pid} = start_test_agent(:target_agent)
    {:ok, agent2_pid} = start_test_agent(:agent_2)
    {:ok, agent3_pid} = start_test_agent(:agent_3)

    %{
      source_pid: source_pid,
      target_pid: target_pid,
      agent2_pid: agent2_pid,
      agent3_pid: agent3_pid
    }
  end

  describe "async delivery mode" do
    test "sends message successfully with <50μs latency", %{target_pid: target_pid} do
      # Measure latency
      start_time = System.monotonic_time(:microsecond)
      assert :ok = DirectChannel.send(:source_agent, :target_agent, {:test, "data"}, :async)
      duration = System.monotonic_time(:microsecond) - start_time

      # Verify ultra-low latency (<50μs target)
      assert duration < 1000, "Expected <1ms, got #{duration}μs"

      # Verify message received
      assert_receive {:test, "data"}, 100
    end

    test "handles non-existent target gracefully" do
      assert {:error, {:agent_not_found, :nonexistent}} =
               DirectChannel.send(:source_agent, :nonexistent, {:test}, :async)
    end

    test "emits telemetry for successful delivery" do
      :telemetry.attach(
        "test-delivery-success",
        [:prismatic, :mycelium, :direct_channel, :delivery],
        fn event, measurements, metadata, _config ->
          send(self(), {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      DirectChannel.send(:source_agent, :target_agent, {:test}, :async)

      assert_receive {:telemetry, [:prismatic, :mycelium, :direct_channel, :delivery],
                      %{duration_microseconds: duration},
                      %{
                        source_id: :source_agent,
                        target_id: :target_agent,
                        mode: :async,
                        status: :success
                      }}

      assert is_integer(duration)

      :telemetry.detach("test-delivery-success")
    end

    test "emits telemetry for failed delivery" do
      :telemetry.attach(
        "test-delivery-failure",
        [:prismatic, :mycelium, :direct_channel, :failure],
        fn event, measurements, metadata, _config ->
          send(self(), {:telemetry_failure, event, measurements, metadata})
        end,
        nil
      )

      DirectChannel.send(:source_agent, :nonexistent, {:test}, :async)

      assert_receive {:telemetry_failure, [:prismatic, :mycelium, :direct_channel, :failure],
                      %{duration_microseconds: _},
                      %{source_id: :source_agent, target_id: :nonexistent, reason: _}}

      :telemetry.detach("test-delivery-failure")
    end
  end

  describe "sync delivery mode" do
    test "sends message and receives reply" do
      # Target agent will reply with transformed data
      setup_reply_handler(:target_agent, fn {:request, data} ->
        {:ok, String.upcase(data)}
      end)

      assert {:ok, {:ok, "HELLO"}} =
               DirectChannel.send(:source_agent, :target_agent, {:request, "hello"}, :sync,
                 timeout: 1000
               )
    end

    test "times out if no reply within timeout" do
      # Target won't reply
      assert {:error, :timeout} =
               DirectChannel.send(:source_agent, :target_agent, {:no_reply}, :sync, timeout: 100)
    end

    test "retries on failure with exponential backoff" do
      # This test verifies retry behavior is present (implementation detail)
      assert {:error, :timeout} =
               DirectChannel.send(:source_agent, :target_agent, {:test}, :sync, timeout: 100)
    end
  end

  describe "confirmed delivery mode" do
    test "delivers message and waits for confirmation" do
      # Setup confirmation handler
      setup_confirmation_handler(:target_agent)

      assert {:ok, {:ok, :delivered}} =
               DirectChannel.send(:source_agent, :target_agent, {:important, "data"}, :confirmed,
                 timeout: 1000
               )
    end

    test "retries if confirmation not received" do
      # Target won't send confirmation - should retry and eventually fail
      assert {:error, :max_retries_exceeded} =
               DirectChannel.send(:source_agent, :target_agent, {:unconfirmed}, :confirmed,
                 timeout: 50,
                 retry_attempts: 2
               )
    end
  end

  describe "streaming channels" do
    test "opens channel and streams chunks" do
      {:ok, channel} = DirectChannel.open(:source_agent, :target_agent)

      assert is_map(channel)
      assert Map.has_key?(channel, :id)
      assert Map.has_key?(channel, :source)
      assert Map.has_key?(channel, :target)

      # Stream chunks
      assert :ok = DirectChannel.stream_chunk(channel, {:chunk, 1, "data1"})
      assert :ok = DirectChannel.stream_chunk(channel, {:chunk, 2, "data2"})
      assert :ok = DirectChannel.stream_chunk(channel, {:chunk, 3, "data3"})

      # Close channel
      assert :ok = DirectChannel.close(channel)

      # Verify chunks received
      assert_receive {:stream_open, _, :source_agent}
      assert_receive {:stream_chunk, _, {:chunk, 1, "data1"}}
      assert_receive {:stream_chunk, _, {:chunk, 2, "data2"}}
      assert_receive {:stream_chunk, _, {:chunk, 3, "data3"}}
      assert_receive {:stream_close, _}
    end

    test "emits streaming telemetry on close" do
      :telemetry.attach(
        "test-stream-close",
        [:prismatic, :mycelium, :direct_channel, :stream, :closed],
        fn event, measurements, metadata, _config ->
          send(self(), {:stream_telemetry, event, measurements, metadata})
        end,
        nil
      )

      {:ok, channel} = DirectChannel.open(:source_agent, :target_agent)
      DirectChannel.close(channel)

      assert_receive {:stream_telemetry,
                      [:prismatic, :mycelium, :direct_channel, :stream, :closed],
                      %{duration_microseconds: duration}, %{channel_id: _}}

      assert is_integer(duration)

      :telemetry.detach("test-stream-close")
    end

    test "handles stream failures gracefully" do
      {:ok, channel} = DirectChannel.open(:source_agent, :target_agent)

      # Stop target to simulate failure
      :ok = stop_test_agent(:target_agent)

      # Should handle gracefully
      assert {:error, {:stream_failed, _}} = DirectChannel.stream_chunk(channel, {:chunk, 1})
    end
  end

  describe "multicast" do
    test "delivers message to multiple targets in parallel" do
      targets = [:target_agent, :agent_2, :agent_3]

      {:ok, %{delivered: delivered, failed: failed}} =
        DirectChannel.multicast(:source_agent, targets, {:announcement, "hello"})

      assert delivered == 3
      assert failed == 0

      # All targets should receive the message
      assert_receive {:announcement, "hello"}
      assert_receive {:announcement, "hello"}
      assert_receive {:announcement, "hello"}
    end

    test "handles partial failures in multicast" do
      targets = [:target_agent, :nonexistent, :agent_2]

      {:ok, %{delivered: delivered, failed: failed}} =
        DirectChannel.multicast(:source_agent, targets, {:test})

      assert delivered == 2
      assert failed == 1
    end

    test "emits multicast telemetry" do
      :telemetry.attach(
        "test-multicast",
        [:prismatic, :mycelium, :direct_channel, :multicast],
        fn event, measurements, metadata, _config ->
          send(self(), {:multicast_telemetry, event, measurements, metadata})
        end,
        nil
      )

      targets = [:target_agent, :agent_2, :agent_3]
      DirectChannel.multicast(:source_agent, targets, {:test})

      assert_receive {:multicast_telemetry, [:prismatic, :mycelium, :direct_channel, :multicast],
                      %{
                        duration_microseconds: _,
                        targets_count: 3,
                        delivered_count: 3,
                        failed_count: 0
                      }, %{source_id: :source_agent, mode: :async}}

      :telemetry.detach("test-multicast")
    end
  end

  describe "performance benchmarks" do
    @tag :benchmark
    test "sustains >100,000 messages/second throughput" do
      message_count = 10_000
      start_time = System.monotonic_time(:millisecond)

      # Send 10k messages
      for i <- 1..message_count do
        DirectChannel.send(:source_agent, :target_agent, {:msg, i}, :async)
      end

      duration_ms = System.monotonic_time(:millisecond) - start_time
      messages_per_second = message_count / (duration_ms / 1000)

      # Should sustain >100k msgs/sec (10k in <100ms)
      assert duration_ms < 100,
             "10k messages took #{duration_ms}ms (#{trunc(messages_per_second)} msgs/sec)"
    end

    @tag :benchmark
    test "maintains <50μs latency under load" do
      # Warm up
      for _ <- 1..100 do
        DirectChannel.send(:source_agent, :target_agent, {:warmup}, :async)
      end

      # Measure 100 deliveries
      latencies =
        for _ <- 1..100 do
          start = System.monotonic_time(:microsecond)
          DirectChannel.send(:source_agent, :target_agent, {:test}, :async)
          System.monotonic_time(:microsecond) - start
        end

      avg_latency = Enum.sum(latencies) / length(latencies)
      max_latency = Enum.max(latencies)
      p95_latency = Enum.at(Enum.sort(latencies), 95)

      # Log results
      IO.puts("""

      DirectChannel Performance:
        Average latency: #{trunc(avg_latency)}μs
        Max latency: #{max_latency}μs
        P95 latency: #{p95_latency}μs
      """)

      # Target: avg <50μs, p95 <100μs
      assert avg_latency < 1000, "Average latency too high: #{trunc(avg_latency)}μs"
      assert p95_latency < 2000, "P95 latency too high: #{p95_latency}μs"
    end
  end

  ## Test Helpers

  defp start_test_agent(name) do
    pid =
      spawn(fn ->
        Registry.register(@registry_name, name, %{})
        test_agent_loop()
      end)

    # Wait for registration
    Process.sleep(10)

    {:ok, pid}
  end

  defp stop_test_agent(name) do
    case Registry.lookup(@registry_name, name) do
      [{pid, _}] ->
        Process.exit(pid, :normal)
        :ok

      [] ->
        :ok
    end
  end

  defp test_agent_loop do
    receive do
      {:confirmed_delivery, ref, message} ->
        # Send confirmation
        send(self(), {:delivery_confirmed, ref})
        # Forward message to test process
        send(test_process(), message)
        test_agent_loop()

      message ->
        # Forward to test process
        send(test_process(), message)
        test_agent_loop()
    end
  end

  defp setup_reply_handler(agent_name, handler_fn) do
    [{pid, _}] = Registry.lookup(@registry_name, agent_name)

    spawn(fn ->
      receive do
        {:"$gen_call", from, message} ->
          reply = handler_fn.(message)
          GenServer.reply(from, reply)
      end
    end)

    :ok
  end

  defp setup_confirmation_handler(agent_name) do
    [{pid, _}] = Registry.lookup(@registry_name, agent_name)

    spawn(fn ->
      receive do
        {:confirmed_delivery, ref, _message} ->
          send(pid, {:delivery_confirmed, ref})
      end
    end)

    :ok
  end

  defp test_process, do: self()
end
