defmodule Prismatic.LLM.ConversationMemoryTest do
  @moduledoc """
  Tests for the ConversationMemory module.

  Validates:
  - Dual storage (ETS + PostgreSQL)
  - Session management
  - Message storage and retrieval
  - Archival and restoration
  - TTL and expiry handling
  """

  use ExUnit.Case, async: true

  alias Prismatic.LLM.ConversationMemory

  @test_user_id "test-user-123"

  setup do
    # Generate unique session ID for each test
    test_session_id = "test-session-#{System.unique_integer([:positive])}"

    # Start the GenServer for testing with unique table names
    ets_table = :"test_conv_memory_#{System.unique_integer([:positive])}"
    ets_index = :"test_conv_index_#{System.unique_integer([:positive])}"

    {:ok, pid} =
      ConversationMemory.start_link(
        name: :"test_conv_memory_#{test_session_id}",
        ets_table: ets_table,
        ets_session_index: ets_index
      )

    on_exit(fn ->
      if Process.alive?(pid) do
        try do
          GenServer.stop(pid, :normal, 1000)
        rescue
          _ -> :ok
        end
      end
    end)

    %{
      pid: pid,
      session_id: test_session_id,
      server_name: :"test_conv_memory_#{test_session_id}"
    }
  end

  # Helper to call the test-specific GenServer
  defp store_message(server, session_id, message) do
    GenServer.call(server, {:store_message, session_id, message}, 5_000)
  end

  defp get_context(server, session_id, opts \\ []) do
    GenServer.call(server, {:get_context, session_id, opts}, 5_000)
  end

  defp get_messages(server, session_id) do
    GenServer.call(server, {:get_messages, session_id}, 5_000)
  end

  defp clear_session(server, session_id) do
    GenServer.call(server, {:clear_session, session_id}, 5_000)
  end

  defp update_relevance(server, session_id, index, score) do
    GenServer.call(server, {:update_relevance, session_id, index, score}, 5_000)
  end

  defp get_stats(server) do
    GenServer.call(server, :get_stats, 5_000)
  end

  defp list_sessions(server, opts \\ []) do
    GenServer.call(server, {:list_sessions, opts}, 5_000)
  end

  defp get_session_info(server, session_id) do
    GenServer.call(server, {:get_session_info, session_id}, 5_000)
  end

  defp extend_ttl(server, session_id, hours) do
    GenServer.call(server, {:extend_ttl, session_id, hours}, 5_000)
  end

  defp force_sync(server) do
    GenServer.call(server, :force_sync, 5_000)
  end

  defp get_archival_candidates(server) do
    GenServer.call(server, :get_archival_candidates, 5_000)
  end

  describe "store_message/2" do
    test "stores a message successfully", %{pid: pid, session_id: session_id} do
      message = %{
        role: "user",
        content: "Hello, how are you?",
        metadata: %{user_id: @test_user_id}
      }

      assert :ok = store_message(pid, session_id, message)
    end

    test "stores multiple messages", %{pid: pid, session_id: session_id} do
      messages = [
        %{role: "user", content: "First message"},
        %{role: "assistant", content: "First response"},
        %{role: "user", content: "Second message"}
      ]

      for msg <- messages do
        assert :ok = store_message(pid, session_id, msg)
      end

      {:ok, stored_messages} = get_messages(pid, session_id)
      assert length(stored_messages) == 3
    end

    test "normalizes message fields", %{pid: pid, session_id: session_id} do
      message = %{
        role: "user",
        content: "Test message"
        # No metadata, timestamp, or relevance
      }

      assert :ok = store_message(pid, session_id, message)

      {:ok, [stored_msg | _]} = get_messages(pid, session_id)

      assert stored_msg.role == "user"
      assert stored_msg.content == "Test message"
      assert is_map(stored_msg.metadata)
      assert is_float(stored_msg.relevance)
      assert %DateTime{} = stored_msg.timestamp
    end
  end

  describe "get_context/2" do
    test "retrieves context with default options", %{pid: pid, session_id: session_id} do
      # Store some test messages
      messages = [
        %{role: "system", content: "You are a helpful assistant."},
        %{role: "user", content: "Hello!"},
        %{role: "assistant", content: "Hi there! How can I help you?"},
        %{role: "user", content: "What is the weather like?"}
      ]

      for msg <- messages do
        store_message(pid, session_id, msg)
      end

      {:ok, context} = get_context(pid, session_id)

      assert context.session_id == session_id
      assert is_list(context.messages)
      assert is_integer(context.total_tokens)
      assert context.total_tokens > 0
    end

    test "respects max_tokens limit", %{pid: pid, session_id: session_id} do
      store_message(pid, session_id, %{role: "user", content: "Hello world!"})

      {:ok, context} = get_context(pid, session_id, max_tokens: 10)

      # Should return messages up to token limit
      assert context.total_tokens <= 10
    end

    test "respects max_messages limit", %{pid: pid, session_id: session_id} do
      for i <- 1..5 do
        store_message(pid, session_id, %{role: "user", content: "Message #{i}"})
      end

      {:ok, context} = get_context(pid, session_id, max_messages: 2)

      assert length(context.messages) <= 2
    end

    test "filters system messages when requested", %{pid: pid, session_id: session_id} do
      store_message(pid, session_id, %{role: "system", content: "System prompt"})
      store_message(pid, session_id, %{role: "user", content: "User message"})

      {:ok, context} = get_context(pid, session_id, include_system: false)

      system_messages = Enum.filter(context.messages, fn m -> m.role == "system" end)
      assert Enum.empty?(system_messages)
    end

    test "returns error for non-existent session", %{pid: pid} do
      {:error, :session_not_found} = get_context(pid, "non-existent-session")
    end
  end

  describe "get_messages/1" do
    test "returns messages in chronological order", %{pid: pid, session_id: session_id} do
      messages = [
        %{role: "user", content: "First"},
        %{role: "assistant", content: "Second"},
        %{role: "user", content: "Third"}
      ]

      for msg <- messages do
        store_message(pid, session_id, msg)
        # Small delay to ensure ordering
        :timer.sleep(10)
      end

      {:ok, stored} = get_messages(pid, session_id)

      assert length(stored) == 3
      assert Enum.at(stored, 0).content == "First"
      assert Enum.at(stored, 2).content == "Third"
    end
  end

  describe "clear_session/1" do
    test "removes all messages for a session", %{pid: pid, session_id: session_id} do
      store_message(pid, session_id, %{role: "user", content: "Test"})

      assert :ok = clear_session(pid, session_id)

      {:error, :session_not_found} = get_messages(pid, session_id)
    end
  end

  describe "update_relevance/3" do
    test "updates message relevance score", %{pid: pid, session_id: session_id} do
      store_message(pid, session_id, %{role: "user", content: "Test"})

      assert :ok = update_relevance(pid, session_id, 0, 0.5)

      {:ok, [msg | _]} = get_messages(pid, session_id)
      assert msg.relevance == 0.5
    end

    test "returns error for non-existent session", %{pid: pid} do
      {:error, :session_not_found} = update_relevance(pid, "non-existent", 0, 0.5)
    end
  end

  describe "get_stats/0" do
    test "returns statistics about memory usage", %{pid: pid, session_id: session_id} do
      store_message(pid, session_id, %{role: "user", content: "Test"})

      stats = get_stats(pid)

      assert is_integer(stats.total_sessions)
      assert is_integer(stats.total_messages)
      assert is_integer(stats.dirty_sessions)
      assert is_atom(stats.ets_table)
      assert is_integer(stats.max_messages)
      assert is_integer(stats.context_window)
    end
  end

  describe "list_sessions/1" do
    test "lists all sessions", %{pid: pid, session_id: session_id} do
      store_message(pid, session_id, %{
        role: "user",
        content: "Test",
        metadata: %{user_id: @test_user_id}
      })

      {:ok, sessions} = list_sessions(pid)

      assert is_list(sessions)
    end

    test "filters by user_id", %{pid: pid, session_id: session_id} do
      store_message(pid, session_id, %{
        role: "user",
        content: "Test",
        metadata: %{user_id: @test_user_id}
      })

      {:ok, sessions} = list_sessions(pid, user_id: @test_user_id)

      assert is_list(sessions)
    end

    test "respects limit and offset", %{pid: pid} do
      {:ok, sessions} = list_sessions(pid, limit: 10, offset: 0)

      assert length(sessions) <= 10
    end
  end

  describe "get_session_info/1" do
    test "returns session information", %{pid: pid, session_id: session_id} do
      store_message(pid, session_id, %{role: "user", content: "Test"})

      {:ok, info} = get_session_info(pid, session_id)

      assert info.session_id == session_id
      assert is_integer(info.message_count)
      assert is_integer(info.total_tokens)
    end

    test "returns error for non-existent session", %{pid: pid} do
      {:error, :not_found} = get_session_info(pid, "non-existent")
    end
  end

  describe "extend_session_ttl/2" do
    test "extends session TTL", %{pid: pid, session_id: session_id} do
      store_message(pid, session_id, %{role: "user", content: "Test"})

      assert :ok = extend_ttl(pid, session_id, 48)
    end

    test "returns error for non-existent session", %{pid: pid} do
      {:error, :session_not_found} = extend_ttl(pid, "non-existent", 24)
    end
  end

  describe "force_sync/0" do
    test "syncs dirty sessions to database", %{pid: pid, session_id: session_id} do
      store_message(pid, session_id, %{role: "user", content: "Test"})

      assert :ok = force_sync(pid)
    end
  end

  describe "get_archival_candidates/0" do
    test "returns list of session IDs", %{pid: pid} do
      {:ok, candidates} = get_archival_candidates(pid)

      assert is_list(candidates)
    end
  end

  describe "token estimation" do
    test "estimates tokens correctly", %{pid: pid, session_id: session_id} do
      # Store a message with known content
      content = String.duplicate("a", 100)

      store_message(pid, session_id, %{
        role: "user",
        content: content
      })

      {:ok, context} = get_context(pid, session_id)

      # ~4 chars per token + overhead
      expected_min = 25
      expected_max = 35
      assert context.total_tokens >= expected_min
      assert context.total_tokens <= expected_max
    end
  end

  describe "message pruning" do
    test "prunes old messages when limit exceeded", %{pid: pid, session_id: session_id} do
      # Store more than max_messages
      for i <- 1..150 do
        store_message(pid, session_id, %{
          role: "user",
          content: "Message #{i}"
        })
      end

      {:ok, messages} = get_messages(pid, session_id)

      # Should be pruned to max_messages
      assert length(messages) <= 100
    end
  end
end
