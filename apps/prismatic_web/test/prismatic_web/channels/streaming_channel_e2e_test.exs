defmodule PrismaticWeb.StreamingChannelE2ETest do
  @moduledoc """
  End-to-end tests for StreamingChannel covering complete user workflows.

  Tests the full streaming pipeline:
  - WebSocket connection → Channel → OpenAI → Token delivery
  - Error scenarios and recovery
  - Concurrent streams from multiple users
  - Stream interruption and cleanup
  """

  use PrismaticWeb.ChannelCase
  # Sequential for proper state isolation
  use ExUnit.Case, async: false

  alias Phoenix.Socket.Message
  alias Phoenix.Socket.Reply
  alias PrismaticWeb.StreamingChannel
  alias PrismaticWeb.UserSocket

  @moduletag :e2e

  describe "end-to-end streaming flow" do
    test "complete streaming workflow with mock LLM" do
      session_id = "e2e_session_#{System.unique_integer()}"

      # Step 1: Client connects to streaming channel
      {:ok, _, socket} =
        UserSocket
        |> socket("user_id", %{user_id: "test_user"})
        |> subscribe_and_join(StreamingChannel, "streaming:#{session_id}", %{})

      # Verify initial state
      assert socket.assigns.session_id == session_id
      assert socket.assigns.is_streaming == false

      # Step 2: Start streaming with comprehensive parameters
      params = %{
        "prompt" => "Write a short poem about Elixir programming",
        "model" => "gpt-4o",
        "provider" => "openai",
        "temperature" => 0.8,
        "max_tokens" => 100
      }

      push(socket, "start_stream", params)

      # Step 3: Verify stream lifecycle events
      assert_push "stream_start", %{stream_ref: stream_ref}
      assert is_binary(stream_ref)

      # Should receive stream completion
      assert_receive %Message{
                       topic: "streaming:" <> ^session_id,
                       event: "stream_complete",
                       payload: %{response: response, usage: usage}
                     },
                     5000

      # Step 4: Verify response quality
      assert is_binary(response)
      assert String.length(response) > 0

      # Step 5: Verify usage tracking
      assert is_map(usage)
      assert usage.total_tokens > 0
      assert usage.input_tokens > 0
      assert usage.output_tokens > 0
    end

    test "concurrent streaming from multiple users" do
      # Create multiple sessions
      sessions = for i <- 1..3, do: "concurrent_session_#{i}_#{System.unique_integer()}"

      # Connect all sessions
      sockets =
        Enum.map(sessions, fn session_id ->
          {:ok, _, socket} =
            UserSocket
            |> socket("user_#{session_id}", %{user_id: "user_#{session_id}"})
            |> subscribe_and_join(StreamingChannel, "streaming:#{session_id}", %{})

          {session_id, socket}
        end)

      # Start streaming on all sessions simultaneously
      Enum.each(sockets, fn {session_id, socket} ->
        push(socket, "start_stream", %{
          "prompt" => "Count to 5 for session #{session_id}",
          "model" => "gpt-3.5-turbo"
        })
      end)

      # Verify all streams start
      Enum.each(sessions, fn _session_id ->
        assert_push "stream_start", _payload, 1000
      end)

      # Verify all streams complete independently
      Enum.each(sessions, fn session_id ->
        assert_receive %Message{
                         topic: "streaming:" <> ^session_id,
                         event: "stream_complete"
                       },
                       10_000
      end)
    end

    test "stream interruption workflow" do
      session_id = "interrupt_session_#{System.unique_integer()}"

      {:ok, _, socket} =
        UserSocket
        |> socket("user_id", %{user_id: "test_user"})
        |> subscribe_and_join(StreamingChannel, "streaming:#{session_id}", %{})

      # Start a stream
      push(socket, "start_stream", %{
        "prompt" => "Write a very long story",
        "max_tokens" => 1000
      })

      assert_push "stream_start", _payload

      # Wait a bit then stop the stream
      Process.sleep(50)
      ref = push(socket, "stop_stream", %{})

      # Should receive stop confirmation (or error if stream already completed)
      receive do
        %Reply{ref: ^ref, status: :ok} -> :ok
        %Reply{ref: ^ref, status: :error, payload: %{reason: "not_streaming"}} -> :ok
      after
        100 -> flunk("No reply received for stop_stream")
      end

      # Only check for stream_stopped if we actually stopped the stream
      receive do
        %Message{event: "stream_stopped"} -> :ok
      after
        # Stream might have already completed
        100 -> :ok
      end
    end

    test "error handling and recovery" do
      session_id = "error_session_#{System.unique_integer()}"

      {:ok, _, socket} =
        UserSocket
        |> socket("user_id", %{user_id: "test_user"})
        |> subscribe_and_join(StreamingChannel, "streaming:#{session_id}", %{})

      # Test stopping stream when not streaming
      ref = push(socket, "stop_stream", %{})
      assert_reply ref, :error, %{reason: "not_streaming"}

      # Test unknown events are ignored
      ref = push(socket, "unknown_event", %{some: "data"})
      refute_reply ref, :error, _payload

      # Test empty prompt handling
      push(socket, "start_stream", %{"prompt" => ""})
      assert_push "stream_start", _payload

      # Should still complete (mock handles empty prompts)
      assert_receive %Message{
                       event: "stream_complete"
                     },
                     5000
    end
  end

  describe "streaming performance tests" do
    @tag :performance
    test "stream latency measurement" do
      session_id = "perf_session_#{System.unique_integer()}"

      {:ok, _, socket} =
        UserSocket
        |> socket("user_id", %{user_id: "test_user"})
        |> subscribe_and_join(StreamingChannel, "streaming:#{session_id}", %{})

      # Measure time from start_stream to first response
      start_time = System.monotonic_time(:millisecond)

      push(socket, "start_stream", %{
        "prompt" => "Say hello",
        "max_tokens" => 5
      })

      assert_push "stream_start", _payload
      first_response_time = System.monotonic_time(:millisecond)

      # Latency should be reasonable (< 100ms for mock)
      latency = first_response_time - start_time
      assert latency < 100, "Stream start latency too high: #{latency}ms"

      # Wait for completion
      assert_receive %Message{
                       event: "stream_complete"
                     },
                     5000
    end

    @tag :performance
    test "memory usage during streaming" do
      session_id = "memory_session_#{System.unique_integer()}"

      {:ok, _, socket} =
        UserSocket
        |> socket("user_id", %{user_id: "test_user"})
        |> subscribe_and_join(StreamingChannel, "streaming:#{session_id}", %{})

      # Measure memory before
      memory_before =
        case :erlang.process_info(self(), :memory) do
          {_, mem} when is_integer(mem) -> mem
          _ -> 0
        end

      # Start streaming
      push(socket, "start_stream", %{
        "prompt" => "Generate a medium-length response",
        "max_tokens" => 200
      })

      assert_push "stream_start", _payload

      # Wait for completion
      assert_receive %Message{
                       event: "stream_complete"
                     },
                     5000

      # Give GC a chance
      :erlang.garbage_collect()
      Process.sleep(10)

      # Measure memory after
      memory_after =
        case :erlang.process_info(self(), :memory) do
          {_, mem} when is_integer(mem) -> mem
          _ -> 0
        end

      # Memory growth should be reasonable (< 1MB for test)
      memory_growth = memory_after - memory_before
      assert memory_growth < 1_000_000, "Memory growth too high: #{memory_growth} bytes"
    end
  end
end
