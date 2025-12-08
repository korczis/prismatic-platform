defmodule PrismaticWeb.StreamingChannelTest do
  @moduledoc """
  Tests for the StreamingChannel Phoenix Channel.

  Tests cover:
  - Channel joining
  - Stream lifecycle (start, tokens, complete)
  - Error handling
  - Stream interruption
  """

  use PrismaticWeb.ChannelCase

  alias PrismaticWeb.StreamingChannel
  alias PrismaticWeb.UserSocket

  @session_id "test_session_123"

  setup do
    # Create socket directly with assigns (bypasses JWT auth for testing)
    # This matches the pattern used in MirrorChannelTest and AudioChannelTest
    {:ok, _, socket} =
      UserSocket
      |> socket("user_id", %{user_id: "test_user"})
      |> subscribe_and_join(StreamingChannel, "streaming:#{@session_id}", %{})

    {:ok, socket: socket}
  end

  describe "join/3" do
    test "joins channel with valid session_id", %{socket: socket} do
      assert socket.assigns.session_id == @session_id
      assert socket.assigns.is_streaming == false
      assert socket.assigns.stream_task == nil
    end

    test "joins with unique session IDs" do
      {:ok, _, _socket1} =
        UserSocket
        |> socket("user_id_1", %{user_id: "test_user_1"})
        |> subscribe_and_join(StreamingChannel, "streaming:session_1", %{})

      {:ok, _, _socket2} =
        UserSocket
        |> socket("user_id_2", %{user_id: "test_user_2"})
        |> subscribe_and_join(StreamingChannel, "streaming:session_2", %{})

      # Both joins succeed independently
      assert true
    end
  end

  describe "start_stream" do
    test "rejects start_stream when already streaming", %{socket: socket} do
      # Start first stream
      push(socket, "start_stream", %{"prompt" => "First prompt"})

      # Immediately try to start second stream (before first completes)
      # This tests the guard clause in handle_in/3
      ref = push(socket, "start_stream", %{"prompt" => "Second prompt"})

      # Should receive error reply for second stream
      assert_reply ref, :error, %{reason: "already_streaming"}

      # First stream should still complete normally
      assert_push "stream_start", _payload
      assert_receive %Phoenix.Socket.Message{event: "stream_complete"}, 5000
    end

    test "accepts start_stream parameters", %{socket: socket} do
      # This test would require mocking the LLM client
      # For now, we just verify the channel accepts the message format
      params = %{
        "prompt" => "Hello, AI!",
        "model" => "gpt-4o",
        "provider" => "openai",
        "temperature" => 0.7,
        "max_tokens" => 2000
      }

      # Push the event (actual streaming would require mocked LLM)
      ref = push(socket, "start_stream", params)

      # In a full test with mocking, we'd assert_push "stream_start"
      # For now, we expect the push to be accepted
      refute_reply ref, :error, _
    end
  end

  describe "stop_stream" do
    test "returns error when not streaming", %{socket: socket} do
      ref = push(socket, "stop_stream", %{})

      assert_reply ref, :error, %{reason: "not_streaming"}
    end
  end

  describe "message handling" do
    test "ignores unknown events", %{socket: socket} do
      # Unknown events should be silently ignored
      ref = push(socket, "unknown_event", %{})

      # No crash, socket remains valid
      refute_reply ref, :error, _
    end
  end
end
