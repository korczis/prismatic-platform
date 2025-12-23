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

  use ExUnit.Case, async: false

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
    GenServer.call(server, {:store_message, session_id, message})
  end

  defp get_context(server, session_id, opts \\ []) do
    GenServer.call(server, {:get_context, session_id, opts})
  end

  defp get_messages(server, session_id) do
    GenServer.call(server, {:get_messages, session_id})
  end

  defp clear_session(server, session_id) do
    GenServer.call(server, {:clear_session, session_id})
  end

  defp update_relevance(server, session_id, index, score) do
    GenServer.call(server, {:update_relevance, session_id, index, score})
  end

  defp get_stats(server) do
    GenServer.call(server, :get_stats)
  end

  defp list_sessions(server, opts \\ []) do
    GenServer.call(server, {:list_sessions, opts})
  end

  defp get_session_info(server, session_id) do
    GenServer.call(server, {:get_session_info, session_id})
  end

  defp extend_ttl(server, session_id, hours) do
    GenServer.call(server, {:extend_ttl, session_id, hours})
  end

  defp force_sync(server) do
    GenServer.call(server, :force_sync)
  end

  defp get_archival_candidates(server) do
    GenServer.call(server, :get_archival_candidates)
  end

  describe "store_message/2" do
    test "stores a message successfully" do
      message = %{
        role: "user",
        content: "Hello, how are you?",
        metadata: %{user_id: @test_user_id}
      }

      assert :ok = ConversationMemory.store_message(@test_session_id, message)
    end

    test "stores multiple messages" do
      messages = [
        %{role: "user", content: "First message"},
        %{role: "assistant", content: "First response"},
        %{role: "user", content: "Second message"}
      ]

      for msg <- messages do
        assert :ok = ConversationMemory.store_message(@test_session_id, msg)
      end

      {:ok, stored_messages} = ConversationMemory.get_messages(@test_session_id)
      assert length(stored_messages) == 3
    end

    test "normalizes message fields" do
      message = %{
        role: "user",
        content: "Test message"
        # No metadata, timestamp, or relevance
      }

      assert :ok = ConversationMemory.store_message(@test_session_id, message)

      {:ok, [stored_msg | _]} = ConversationMemory.get_messages(@test_session_id)

      assert stored_msg.role == "user"
      assert stored_msg.content == "Test message"
      assert is_map(stored_msg.metadata)
      assert is_float(stored_msg.relevance)
      assert %DateTime{} = stored_msg.timestamp
    end
  end

  describe "get_context/2" do
    setup do
      # Store some test messages
      messages = [
        %{role: "system", content: "You are a helpful assistant."},
        %{role: "user", content: "Hello!"},
        %{role: "assistant", content: "Hi there! How can I help you?"},
        %{role: "user", content: "What is the weather like?"}
      ]

      for msg <- messages do
        ConversationMemory.store_message(@test_session_id, msg)
      end

      :ok
    end

    test "retrieves context with default options" do
      {:ok, context} = ConversationMemory.get_context(@test_session_id)

      assert context.session_id == @test_session_id
      assert is_list(context.messages)
      assert is_integer(context.total_tokens)
      assert context.total_tokens > 0
    end

    test "respects max_tokens limit" do
      {:ok, context} = ConversationMemory.get_context(@test_session_id, max_tokens: 10)

      # Should return fewer messages due to token limit
      assert context.total_tokens <= 10
    end

    test "respects max_messages limit" do
      {:ok, context} = ConversationMemory.get_context(@test_session_id, max_messages: 2)

      assert length(context.messages) <= 2
    end

    test "filters system messages when requested" do
      {:ok, context} = ConversationMemory.get_context(@test_session_id, include_system: false)

      system_messages = Enum.filter(context.messages, fn m -> m.role == "system" end)
      assert Enum.empty?(system_messages)
    end

    test "returns error for non-existent session" do
      {:error, :session_not_found} = ConversationMemory.get_context("non-existent-session")
    end
  end

  describe "get_messages/1" do
    test "returns messages in chronological order" do
      messages = [
        %{role: "user", content: "First"},
        %{role: "assistant", content: "Second"},
        %{role: "user", content: "Third"}
      ]

      for msg <- messages do
        ConversationMemory.store_message(@test_session_id, msg)
        # Small delay to ensure ordering
        :timer.sleep(10)
      end

      {:ok, stored} = ConversationMemory.get_messages(@test_session_id)

      assert length(stored) == 3
      assert Enum.at(stored, 0).content == "First"
      assert Enum.at(stored, 2).content == "Third"
    end
  end

  describe "store_turn/4" do
    test "stores both user and assistant messages" do
      assert :ok =
               ConversationMemory.store_turn(
                 @test_session_id,
                 "What is 2 + 2?",
                 "2 + 2 equals 4.",
                 model: "claude-3-opus",
                 usage: %{input_tokens: 10, output_tokens: 15}
               )

      {:ok, messages} = ConversationMemory.get_messages(@test_session_id)

      assert length(messages) == 2
      assert Enum.at(messages, 0).role == "user"
      assert Enum.at(messages, 1).role == "assistant"
      assert Enum.at(messages, 1).metadata.model == "claude-3-opus"
    end
  end

  describe "clear_session/1" do
    test "removes all messages for a session" do
      ConversationMemory.store_message(@test_session_id, %{role: "user", content: "Test"})

      assert :ok = ConversationMemory.clear_session(@test_session_id)

      {:error, :session_not_found} = ConversationMemory.get_messages(@test_session_id)
    end
  end

  describe "update_relevance/3" do
    test "updates message relevance score" do
      ConversationMemory.store_message(@test_session_id, %{role: "user", content: "Test"})

      assert :ok = ConversationMemory.update_relevance(@test_session_id, 0, 0.5)

      {:ok, [msg | _]} = ConversationMemory.get_messages(@test_session_id)
      assert msg.relevance == 0.5
    end

    test "returns error for non-existent session" do
      {:error, :session_not_found} = ConversationMemory.update_relevance("non-existent", 0, 0.5)
    end
  end

  describe "get_stats/0" do
    test "returns statistics about memory usage" do
      ConversationMemory.store_message(@test_session_id, %{role: "user", content: "Test"})

      stats = ConversationMemory.get_stats()

      assert is_integer(stats.total_sessions)
      assert is_integer(stats.total_messages)
      assert is_integer(stats.dirty_sessions)
      assert is_atom(stats.ets_table)
      assert is_integer(stats.max_messages)
      assert is_integer(stats.context_window)
    end
  end

  describe "list_sessions/1" do
    test "lists all sessions" do
      ConversationMemory.store_message(@test_session_id, %{
        role: "user",
        content: "Test",
        metadata: %{user_id: @test_user_id}
      })

      {:ok, sessions} = ConversationMemory.list_sessions()

      assert is_list(sessions)
    end

    test "filters by user_id" do
      ConversationMemory.store_message(@test_session_id, %{
        role: "user",
        content: "Test",
        metadata: %{user_id: @test_user_id}
      })

      {:ok, sessions} = ConversationMemory.list_sessions(user_id: @test_user_id)

      assert is_list(sessions)
    end

    test "respects limit and offset" do
      {:ok, sessions} = ConversationMemory.list_sessions(limit: 10, offset: 0)

      assert length(sessions) <= 10
    end
  end

  describe "get_session_info/1" do
    test "returns session information" do
      ConversationMemory.store_message(@test_session_id, %{role: "user", content: "Test"})

      {:ok, info} = ConversationMemory.get_session_info(@test_session_id)

      assert info.session_id == @test_session_id
      assert is_integer(info.message_count)
      assert is_integer(info.total_tokens)
    end

    test "returns error for non-existent session" do
      {:error, :not_found} = ConversationMemory.get_session_info("non-existent")
    end
  end

  describe "extend_session_ttl/2" do
    test "extends session TTL" do
      ConversationMemory.store_message(@test_session_id, %{role: "user", content: "Test"})

      assert :ok = ConversationMemory.extend_session_ttl(@test_session_id, 48)
    end

    test "returns error for non-existent session" do
      {:error, :session_not_found} = ConversationMemory.extend_session_ttl("non-existent", 24)
    end
  end

  describe "force_sync/0" do
    test "syncs dirty sessions to database" do
      ConversationMemory.store_message(@test_session_id, %{role: "user", content: "Test"})

      assert :ok = ConversationMemory.force_sync()
    end
  end

  describe "get_archival_candidates/0" do
    test "returns list of session IDs" do
      {:ok, candidates} = ConversationMemory.get_archival_candidates()

      assert is_list(candidates)
    end
  end

  describe "token estimation" do
    test "estimates tokens correctly" do
      # Store a message with known content
      content = String.duplicate("a", 100)

      ConversationMemory.store_message(@test_session_id, %{
        role: "user",
        content: content
      })

      {:ok, context} = ConversationMemory.get_context(@test_session_id)

      # ~4 chars per token + overhead
      expected_min = 25
      expected_max = 35
      assert context.total_tokens >= expected_min
      assert context.total_tokens <= expected_max
    end
  end

  describe "message pruning" do
    test "prunes old messages when limit exceeded" do
      # Store more than max_messages
      for i <- 1..150 do
        ConversationMemory.store_message(@test_session_id, %{
          role: "user",
          content: "Message #{i}"
        })
      end

      {:ok, messages} = ConversationMemory.get_messages(@test_session_id)

      # Should be pruned to max_messages
      assert length(messages) <= 100
    end
  end
end
