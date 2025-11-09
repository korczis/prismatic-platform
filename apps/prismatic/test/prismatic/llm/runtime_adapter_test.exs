defmodule Prismatic.LLM.RuntimeAdapterTest do
  @moduledoc """
  Comprehensive test suite for Prismatic.LLM.RuntimeAdapter.

  Tests all major functionality including:
  - Request/response handling
  - Session management
  - Provider coordination
  - Blackboard integration
  - UI broadcasting
  - Circuit breaker functionality
  - Error handling
  - Telemetry emission
  """

  use ExUnit.Case, async: false
  use Prismatic.DataCase

  alias Prismatic.LLM.RuntimeAdapter
  alias Prismatic.Blackboard

  import ExUnit.CaptureLog
  import Mox

  # Ensure mocks are verified after each test
  setup :verify_on_exit!

  # Mock modules for testing
  defmodule MockLLMClient do
    def chat(_messages, _opts) do
      {:ok, %{content: "Mock response", usage: %{total_tokens: 10}}}
    end

    def health_check(_opts \\ []) do
      :ok
    end
  end

  defmodule MockBlackboard do
    def post_frame(_frame), do: :ok
    def add_dependency(_frame_id, _depends_on_id), do: :ok
    def ping, do: :ok
  end

  setup do
    # Start RuntimeAdapter for testing
    {:ok, _pid} =
      RuntimeAdapter.start_link(
        blackboard_enabled: true,
        ui_broadcast_enabled: true,
        # Disable MCP for testing
        mcp_enabled: false,
        circuit_breaker: %{
          failure_threshold: 3,
          recovery_timeout: 1000
        }
      )

    # Ensure ETS table is clean
    :ets.delete_all_objects(:runtime_adapter_sessions)

    :ok
  end

  describe "send_request/1" do
    test "successfully sends request with valid parameters" do
      opts = [
        provider: :ollama,
        prompt: "Hello, world!",
        session_id: "test_session_123"
      ]

      # Mock LLM.chat to return success
      expect(Prismatic.LLM, :chat, fn _prompt, _context, _opts ->
        {:ok, "Hello! How can I help you?"}
      end)

      assert {:ok, response} = RuntimeAdapter.send_request(opts)
      assert response.content == "Hello! How can I help you?"
      assert response.provider == :ollama
      assert response.session_id == "test_session_123"
      assert is_number(response.duration_ms)
      assert is_binary(response.request_id)
    end

    test "fails with missing prompt" do
      opts = [
        provider: :ollama,
        session_id: "test_session_123"
      ]

      assert {:error, :prompt_required} = RuntimeAdapter.send_request(opts)
    end

    test "fails with empty prompt" do
      opts = [
        provider: :ollama,
        prompt: "",
        session_id: "test_session_123"
      ]

      assert {:error, :prompt_required} = RuntimeAdapter.send_request(opts)
    end

    test "fails with missing session_id" do
      opts = [
        provider: :ollama,
        prompt: "Hello, world!"
      ]

      assert {:error, :session_id_required} = RuntimeAdapter.send_request(opts)
    end

    test "fails with invalid provider" do
      opts = [
        provider: :invalid_provider,
        prompt: "Hello, world!",
        session_id: "test_session_123"
      ]

      assert {:error, :invalid_provider} = RuntimeAdapter.send_request(opts)
    end

    test "handles LLM provider errors gracefully" do
      opts = [
        provider: :ollama,
        prompt: "Hello, world!",
        session_id: "test_session_123"
      ]

      # Mock LLM.chat to return error
      expect(Prismatic.LLM, :chat, fn _prompt, _context, _opts ->
        {:error, :provider_unavailable}
      end)

      assert {:error, :provider_unavailable} = RuntimeAdapter.send_request(opts)
    end

    test "creates session when none exists" do
      session_id = "new_session_123"

      opts = [
        provider: :ollama,
        prompt: "Hello, world!",
        session_id: session_id
      ]

      expect(Prismatic.LLM, :chat, fn _prompt, _context, _opts ->
        {:ok, "Hello! How can I help you?"}
      end)

      assert {:error, :not_found} = RuntimeAdapter.get_session(session_id)

      assert {:ok, _response} = RuntimeAdapter.send_request(opts)

      assert {:ok, session} = RuntimeAdapter.get_session(session_id)
      assert session.session_id == session_id
      assert session.request_count == 1
      assert Map.has_key?(session.provider_stats, :ollama)
    end

    test "updates existing session stats" do
      session_id = "existing_session_123"

      opts = [
        provider: :ollama,
        prompt: "First message",
        session_id: session_id
      ]

      expect(Prismatic.LLM, :chat, 2, fn _prompt, _context, _opts ->
        {:ok, "Response"}
      end)

      # First request
      assert {:ok, _response} = RuntimeAdapter.send_request(opts)

      # Second request
      opts2 = Keyword.put(opts, :prompt, "Second message")
      assert {:ok, _response} = RuntimeAdapter.send_request(opts2)

      assert {:ok, session} = RuntimeAdapter.get_session(session_id)
      assert session.request_count == 2
      assert session.provider_stats[:ollama] == 2
    end

    test "emits telemetry events" do
      opts = [
        provider: :ollama,
        prompt: "Hello, world!",
        session_id: "telemetry_session_123"
      ]

      expect(Prismatic.LLM, :chat, fn _prompt, _context, _opts ->
        {:ok, "Hello! How can I help you?"}
      end)

      # Capture telemetry events
      telemetry_events = []

      :telemetry.attach_many(
        "test_runtime_adapter",
        [
          [:prismatic, :runtime_adapter, :request, :start],
          [:prismatic, :runtime_adapter, :request, :stop],
          [:prismatic, :runtime_adapter, :session, :created]
        ],
        fn event, measurements, metadata, _config ->
          send(self(), {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      assert {:ok, _response} = RuntimeAdapter.send_request(opts)

      # Verify telemetry events
      assert_receive {:telemetry, [:prismatic, :runtime_adapter, :request, :start], _, metadata}
      assert metadata.provider == :ollama

      assert_receive {:telemetry, [:prismatic, :runtime_adapter, :request, :stop], measurements,
                      metadata}

      assert measurements.duration > 0
      assert metadata.status == :success

      assert_receive {:telemetry, [:prismatic, :runtime_adapter, :session, :created], _, metadata}
      assert metadata.session_id == "telemetry_session_123"

      :telemetry.detach("test_runtime_adapter")
    end
  end

  describe "stream_request/1" do
    test "successfully starts streaming request" do
      opts = [
        provider: :ollama,
        prompt: "Write a story",
        session_id: "stream_session_123"
      ]

      # Mock LLM.stream to return a stream
      mock_stream =
        Stream.map(["Hello", " world", "!"], fn chunk ->
          %{content: chunk}
        end)

      expect(Prismatic.LLM, :stream, fn _prompt, _context, _opts ->
        {:ok, mock_stream}
      end)

      assert {:ok, stream} = RuntimeAdapter.stream_request(opts)
      assert is_function(stream)

      # Consume the stream
      chunks = Enum.to_list(stream)
      assert length(chunks) == 3
      assert hd(chunks).content == "Hello"
      assert hd(chunks).provider == :ollama
      assert hd(chunks).session_id == "stream_session_123"
    end

    test "fails streaming with invalid parameters" do
      opts = [
        provider: :ollama,
        session_id: "stream_session_123"
        # Missing prompt
      ]

      assert {:error, :prompt_required} = RuntimeAdapter.stream_request(opts)
    end

    test "handles streaming errors" do
      opts = [
        provider: :ollama,
        prompt: "Write a story",
        session_id: "stream_session_123"
      ]

      expect(Prismatic.LLM, :stream, fn _prompt, _context, _opts ->
        {:error, :streaming_not_supported}
      end)

      assert {:error, :streaming_not_supported} = RuntimeAdapter.stream_request(opts)
    end
  end

  describe "session management" do
    test "get_session returns error for non-existent session" do
      assert {:error, :not_found} = RuntimeAdapter.get_session("non_existent_session")
    end

    test "list_sessions returns empty list initially" do
      sessions = RuntimeAdapter.list_sessions()
      assert sessions == []
    end

    test "list_sessions returns sessions after creation" do
      session_id = "list_test_session"

      opts = [
        provider: :ollama,
        prompt: "Hello",
        session_id: session_id
      ]

      expect(Prismatic.LLM, :chat, fn _prompt, _context, _opts ->
        {:ok, "Response"}
      end)

      assert {:ok, _response} = RuntimeAdapter.send_request(opts)

      sessions = RuntimeAdapter.list_sessions()
      assert length(sessions) == 1
      assert hd(sessions).session_id == session_id
    end

    test "list_sessions with filtering" do
      # Create multiple sessions with different providers
      expect(Prismatic.LLM, :chat, 2, fn _prompt, _context, _opts ->
        {:ok, "Response"}
      end)

      assert {:ok, _} =
               RuntimeAdapter.send_request(
                 provider: :ollama,
                 prompt: "Hello",
                 session_id: "session_ollama"
               )

      assert {:ok, _} =
               RuntimeAdapter.send_request(
                 provider: :openai,
                 prompt: "Hello",
                 session_id: "session_openai"
               )

      # Test limit filtering
      sessions = RuntimeAdapter.list_sessions(limit: 1)
      assert length(sessions) == 1

      # Test provider filtering
      ollama_sessions = RuntimeAdapter.list_sessions(provider: :ollama)
      assert length(ollama_sessions) == 1
      assert hd(ollama_sessions).provider_stats[:ollama] == 1
    end
  end

  describe "health_check/0" do
    test "returns :ok when all systems healthy" do
      assert :ok = RuntimeAdapter.health_check()
    end

    test "detects blackboard issues when enabled" do
      # Mock Blackboard.ping to fail
      expect(Blackboard, :ping, fn -> {:error, :unreachable} end)

      assert {:error, issues} = RuntimeAdapter.health_check()
      assert :blackboard_unavailable in issues
    end
  end

  describe "get_stats/0" do
    test "returns comprehensive statistics" do
      # Create some sessions and requests
      expect(Prismatic.LLM, :chat, 3, fn _prompt, _context, _opts ->
        {:ok, "Response"}
      end)

      # Different providers and sessions
      assert {:ok, _} =
               RuntimeAdapter.send_request(
                 provider: :ollama,
                 prompt: "Hello",
                 session_id: "stats_session_1"
               )

      assert {:ok, _} =
               RuntimeAdapter.send_request(
                 provider: :openai,
                 prompt: "Hello",
                 session_id: "stats_session_2"
               )

      assert {:ok, _} =
               RuntimeAdapter.send_request(
                 provider: :ollama,
                 prompt: "Another message",
                 session_id: "stats_session_1"
               )

      stats = RuntimeAdapter.get_stats()

      assert stats.total_sessions == 2
      assert stats.total_requests == 3
      assert Map.has_key?(stats.provider_stats, :ollama)
      assert Map.has_key?(stats.provider_stats, :openai)
      assert stats.provider_stats[:ollama][:requests] == 2
      assert stats.provider_stats[:openai][:requests] == 1
      assert is_number(stats.provider_stats[:ollama][:avg_time_ms])
      assert is_float(stats.provider_stats[:ollama][:success_rate])
    end

    test "calculates correct success rates" do
      # Mix successful and failed requests
      expect(Prismatic.LLM, :chat, 3, fn _prompt, _context, opts ->
        case Keyword.get(opts, :provider) do
          :ollama -> {:ok, "Success"}
          :openai -> {:error, :api_error}
        end
      end)

      # Successful request
      assert {:ok, _} =
               RuntimeAdapter.send_request(
                 provider: :ollama,
                 prompt: "Hello",
                 session_id: "success_session"
               )

      # Failed requests
      assert {:error, _} =
               RuntimeAdapter.send_request(
                 provider: :openai,
                 prompt: "Hello",
                 session_id: "fail_session_1"
               )

      assert {:error, _} =
               RuntimeAdapter.send_request(
                 provider: :openai,
                 prompt: "Hello",
                 session_id: "fail_session_2"
               )

      stats = RuntimeAdapter.get_stats()

      assert stats.provider_stats[:ollama][:success_rate] == 1.0
      assert stats.provider_stats[:openai][:success_rate] == 0.0
    end
  end

  describe "circuit breaker" do
    test "opens circuit after threshold failures" do
      session_id = "circuit_test_session"

      # Mock LLM.chat to always fail
      expect(Prismatic.LLM, :chat, 3, fn _prompt, _context, _opts ->
        {:error, :api_error}
      end)

      opts = [
        provider: :ollama,
        prompt: "Hello",
        session_id: session_id
      ]

      # First failure
      assert {:error, :api_error} = RuntimeAdapter.send_request(opts)

      # Second failure
      assert {:error, :api_error} = RuntimeAdapter.send_request(opts)

      # Third failure - should open circuit
      assert {:error, :api_error} = RuntimeAdapter.send_request(opts)

      # Fourth request should be rejected by circuit breaker
      assert {:error, :circuit_open} = RuntimeAdapter.send_request(opts)
    end

    test "resets circuit breaker on successful request" do
      session_id = "circuit_reset_session"

      # One failure
      expect(Prismatic.LLM, :chat, fn _prompt, _context, _opts ->
        {:error, :temporary_error}
      end)

      opts = [
        provider: :ollama,
        prompt: "Hello",
        session_id: session_id
      ]

      assert {:error, :temporary_error} = RuntimeAdapter.send_request(opts)

      # Then success - should reset circuit breaker
      expect(Prismatic.LLM, :chat, fn _prompt, _context, _opts ->
        {:ok, "Success after failure"}
      end)

      assert {:ok, response} = RuntimeAdapter.send_request(opts)
      assert response.content == "Success after failure"

      # Circuit breaker should be reset
      stats = RuntimeAdapter.get_stats()
      assert stats.circuit_breaker.status == :closed
      assert stats.circuit_breaker.failure_count == 0
    end
  end

  describe "blackboard integration" do
    test "stores request and response to blackboard when enabled" do
      session_id = "blackboard_test_session"

      # Mock Blackboard.post_frame to capture frames
      frames = []

      expect(Blackboard, :post_frame, 2, fn frame ->
        send(self(), {:blackboard_frame, frame})
        :ok
      end)

      expect(Blackboard, :add_dependency, fn _response_id, _request_id ->
        :ok
      end)

      expect(Prismatic.LLM, :chat, fn _prompt, _context, _opts ->
        {:ok, "Blackboard test response"}
      end)

      opts = [
        provider: :ollama,
        prompt: "Test blackboard integration",
        session_id: session_id
      ]

      assert {:ok, response} = RuntimeAdapter.send_request(opts)

      # Verify request frame was posted
      assert_receive {:blackboard_frame, request_frame}
      assert request_frame.type == :data
      assert request_frame.content.prompt == "Test blackboard integration"
      assert request_frame.content.session_id == session_id
      assert request_frame.content.provider == :ollama
      assert request_frame.source == "runtime_adapter"

      # Verify response frame was posted
      assert_receive {:blackboard_frame, response_frame}
      assert response_frame.type == :result
      assert response_frame.content.response == "Blackboard test response"
      assert response_frame.content.session_id == session_id
      assert response_frame.content.provider == :ollama
      assert is_number(response_frame.content.duration_ms)
    end

    test "handles blackboard errors gracefully" do
      session_id = "blackboard_error_session"

      # Mock Blackboard.post_frame to fail
      expect(Blackboard, :post_frame, 2, fn _frame ->
        {:error, :blackboard_unavailable}
      end)

      expect(Prismatic.LLM, :chat, fn _prompt, _context, _opts ->
        {:ok, "Response despite blackboard error"}
      end)

      opts = [
        provider: :ollama,
        prompt: "Test blackboard error handling",
        session_id: session_id
      ]

      # Request should still succeed even if blackboard fails
      assert {:ok, response} = RuntimeAdapter.send_request(opts)
      assert response.content == "Response despite blackboard error"
    end
  end

  describe "ui broadcasting" do
    test "broadcasts to UI when enabled" do
      session_id = "broadcast_test_session"

      # Subscribe to session updates
      RuntimeAdapter.subscribe_session(session_id)

      expect(Prismatic.LLM, :chat, fn _prompt, _context, _opts ->
        {:ok, "Broadcast test response"}
      end)

      opts = [
        provider: :ollama,
        prompt: "Test UI broadcasting",
        session_id: session_id
      ]

      assert {:ok, response} = RuntimeAdapter.send_request(opts)

      # Verify UI broadcast message
      assert_receive {:runtime_response, ^session_id, broadcast_data}
      assert broadcast_data.content == "Broadcast test response"
      assert broadcast_data.provider == :ollama
      assert broadcast_data.session_id == session_id
    end

    test "subscribe and unsubscribe from sessions" do
      session_id = "subscribe_test_session"

      # Subscribe
      :ok = RuntimeAdapter.subscribe_session(session_id)

      # Unsubscribe
      :ok = RuntimeAdapter.unsubscribe_session(session_id)

      expect(Prismatic.LLM, :chat, fn _prompt, _context, _opts ->
        {:ok, "No broadcast expected"}
      end)

      opts = [
        provider: :ollama,
        prompt: "Test after unsubscribe",
        session_id: session_id
      ]

      assert {:ok, _response} = RuntimeAdapter.send_request(opts)

      # Should not receive broadcast after unsubscribing
      refute_receive {:runtime_response, ^session_id, _data}, 100
    end
  end

  describe "context building" do
    test "includes conversation history in context" do
      session_id = "context_test_session"

      # First message to establish history
      expect(Prismatic.LLM, :chat, fn prompt, context, _opts ->
        # Verify context structure
        assert Map.has_key?(context, :conversation_id)
        assert is_list(context.history)

        {:ok, "First response"}
      end)

      opts1 = [
        provider: :ollama,
        prompt: "First message",
        session_id: session_id
      ]

      assert {:ok, _response1} = RuntimeAdapter.send_request(opts1)

      # Second message should include first in context
      expect(Prismatic.LLM, :chat, fn prompt, context, _opts ->
        # Should have conversation history
        assert length(context.history) > 0

        {:ok, "Second response"}
      end)

      opts2 = [
        provider: :ollama,
        prompt: "Second message",
        session_id: session_id,
        context: %{additional: "context"}
      ]

      assert {:ok, _response2} = RuntimeAdapter.send_request(opts2)
    end
  end

  describe "provider statistics" do
    test "tracks provider performance metrics" do
      session_id = "metrics_test_session"

      # Simulate different response times
      expect(Prismatic.LLM, :chat, 3, fn _prompt, _context, opts ->
        case Keyword.get(opts, :provider) do
          :ollama ->
            # Simulate 10ms response time
            Process.sleep(10)
            {:ok, "Fast response"}

          :openai ->
            # Simulate 50ms response time
            Process.sleep(50)
            {:ok, "Slower response"}
        end
      end)

      # Send requests to different providers
      assert {:ok, _} =
               RuntimeAdapter.send_request(
                 provider: :ollama,
                 prompt: "Fast request",
                 session_id: "#{session_id}_1"
               )

      assert {:ok, _} =
               RuntimeAdapter.send_request(
                 provider: :openai,
                 prompt: "Slow request",
                 session_id: "#{session_id}_2"
               )

      assert {:ok, _} =
               RuntimeAdapter.send_request(
                 provider: :ollama,
                 prompt: "Another fast request",
                 session_id: "#{session_id}_3"
               )

      stats = RuntimeAdapter.get_stats()

      # Verify provider statistics
      assert stats.provider_stats[:ollama][:requests] == 2
      assert stats.provider_stats[:openai][:requests] == 1

      assert stats.provider_stats[:ollama][:avg_time_ms] <
               stats.provider_stats[:openai][:avg_time_ms]

      assert stats.provider_stats[:ollama][:success_rate] == 1.0
      assert stats.provider_stats[:openai][:success_rate] == 1.0
    end
  end

  describe "error scenarios" do
    test "handles malformed response data gracefully" do
      # Test handle_response with invalid data
      invalid_response = %{invalid: "data"}

      # Should not crash
      assert :ok = RuntimeAdapter.handle_response(invalid_response)
    end

    test "handles timeout scenarios" do
      session_id = "timeout_test_session"

      expect(Prismatic.LLM, :chat, fn _prompt, _context, _opts ->
        {:error, {:timeout, 30000}}
      end)

      opts = [
        provider: :ollama,
        prompt: "Timeout test",
        session_id: session_id
      ]

      assert {:error, {:timeout, 30000}} = RuntimeAdapter.send_request(opts)

      # Verify timeout is recorded in statistics
      stats = RuntimeAdapter.get_stats()
      assert stats.provider_stats[:ollama][:requests] == 1
      assert stats.provider_stats[:ollama][:success_rate] == 0.0
    end

    test "handles concurrent requests safely" do
      session_id = "concurrent_test_session"

      expect(Prismatic.LLM, :chat, 5, fn _prompt, _context, _opts ->
        # Simulate some processing time
        Process.sleep(Enum.random(1..10))
        {:ok, "Concurrent response"}
      end)

      # Send multiple concurrent requests
      tasks =
        1..5
        |> Enum.map(fn i ->
          Task.async(fn ->
            RuntimeAdapter.send_request(
              provider: :ollama,
              prompt: "Concurrent request #{i}",
              session_id: session_id
            )
          end)
        end)

      # All should succeed
      results = Task.await_many(tasks, 5000)

      assert Enum.all?(results, fn result ->
               match?({:ok, _}, result)
             end)

      # Session should have correct request count
      {:ok, session} = RuntimeAdapter.get_session(session_id)
      assert session.request_count == 5
    end
  end

  describe "session cleanup" do
    test "cleans up inactive sessions" do
      # This test would require mocking time progression
      # For now, we'll test the basic structure is in place
      stats = RuntimeAdapter.get_stats()
      assert Map.has_key?(stats, :total_sessions)
      assert Map.has_key?(stats, :active_sessions)
    end
  end

  describe "configuration" do
    test "respects configuration settings" do
      # Start RuntimeAdapter with different settings
      {:ok, pid} =
        RuntimeAdapter.start_link(
          name: RuntimeAdapterTest,
          blackboard_enabled: false,
          ui_broadcast_enabled: false,
          circuit_breaker: %{
            # Very low threshold
            failure_threshold: 1,
            recovery_timeout: 100
          }
        )

      session_id = "config_test_session"

      # Mock LLM to fail
      expect(Prismatic.LLM, :chat, fn _prompt, _context, _opts ->
        {:error, :test_failure}
      end)

      opts = [
        provider: :ollama,
        prompt: "Config test",
        session_id: session_id
      ]

      # Should fail and immediately open circuit due to low threshold
      assert {:error, :test_failure} = GenServer.call(pid, {:send_request, opts}, 5000)
      assert {:error, :circuit_open} = GenServer.call(pid, {:send_request, opts}, 5000)

      GenServer.stop(pid)
    end
  end
end
