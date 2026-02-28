defmodule Prismatic.LLM.StubChatLogTest do
  use ExUnit.Case, async: true

  alias Prismatic.LLM.StubChatLog

  @moduletag :llm_backend

  setup do
    # Start fresh for each test (if using ETS or similar)
    :ok = StubChatLog.clear_all()
    :ok
  end

  describe "fetch/4" do
    test "returns empty list for new channel" do
      messages = StubChatLog.fetch("openai", "general", "main", limit: 50)

      assert messages == []
    end

    test "returns messages in chronological order" do
      # Append messages
      StubChatLog.append("openai", "general", "main", %{
        role: "user",
        content: "First",
        timestamp: ~U[2025-10-05 12:00:00Z]
      })

      StubChatLog.append("openai", "general", "main", %{
        role: "assistant",
        content: "Second",
        timestamp: ~U[2025-10-05 12:00:01Z]
      })

      StubChatLog.append("openai", "general", "main", %{
        role: "user",
        content: "Third",
        timestamp: ~U[2025-10-05 12:00:02Z]
      })

      messages = StubChatLog.fetch("openai", "general", "main", limit: 10)

      assert length(messages) == 3
      assert Enum.at(messages, 0).content == "First"
      assert Enum.at(messages, 1).content == "Second"
      assert Enum.at(messages, 2).content == "Third"
    end

    test "respects limit parameter" do
      # Add 10 messages
      for i <- 1..10 do
        StubChatLog.append("openai", "general", "main", %{
          role: "user",
          content: "Message #{i}",
          timestamp: DateTime.add(~U[2025-10-05 12:00:00Z], i, :second)
        })
      end

      messages = StubChatLog.fetch("openai", "general", "main", limit: 5)

      assert length(messages) == 5
    end

    test "returns most recent messages when limit applied" do
      for i <- 1..10 do
        StubChatLog.append("openai", "general", "main", %{
          role: "user",
          content: "Message #{i}",
          timestamp: DateTime.add(~U[2025-10-05 12:00:00Z], i, :second)
        })
      end

      messages = StubChatLog.fetch("openai", "general", "main", limit: 3)

      # Should get last 3 messages
      assert Enum.at(messages, 0).content == "Message 8"
      assert Enum.at(messages, 1).content == "Message 9"
      assert Enum.at(messages, 2).content == "Message 10"
    end

    test "isolates messages by provider" do
      StubChatLog.append("openai", "general", "main", %{
        role: "user",
        content: "OpenAI message",
        timestamp: ~U[2025-10-05 12:00:00Z]
      })

      StubChatLog.append("anthropic", "general", "main", %{
        role: "user",
        content: "Anthropic message",
        timestamp: ~U[2025-10-05 12:00:00Z]
      })

      openai_messages = StubChatLog.fetch("openai", "general", "main", limit: 10)
      anthropic_messages = StubChatLog.fetch("anthropic", "general", "main", limit: 10)

      assert length(openai_messages) == 1
      assert length(anthropic_messages) == 1
      assert Enum.at(openai_messages, 0).content == "OpenAI message"
      assert Enum.at(anthropic_messages, 0).content == "Anthropic message"
    end

    test "isolates messages by society" do
      StubChatLog.append("openai", "general", "main", %{
        role: "user",
        content: "General message",
        timestamp: ~U[2025-10-05 12:00:00Z]
      })

      StubChatLog.append("openai", "research", "main", %{
        role: "user",
        content: "Research message",
        timestamp: ~U[2025-10-05 12:00:00Z]
      })

      general_messages = StubChatLog.fetch("openai", "general", "main", limit: 10)
      research_messages = StubChatLog.fetch("openai", "research", "main", limit: 10)

      assert length(general_messages) == 1
      assert length(research_messages) == 1
      assert Enum.at(general_messages, 0).content == "General message"
      assert Enum.at(research_messages, 0).content == "Research message"
    end

    test "isolates messages by channel" do
      StubChatLog.append("openai", "general", "main", %{
        role: "user",
        content: "Main channel",
        timestamp: ~U[2025-10-05 12:00:00Z]
      })

      StubChatLog.append("openai", "general", "random", %{
        role: "user",
        content: "Random channel",
        timestamp: ~U[2025-10-05 12:00:00Z]
      })

      main_messages = StubChatLog.fetch("openai", "general", "main", limit: 10)
      random_messages = StubChatLog.fetch("openai", "general", "random", limit: 10)

      assert length(main_messages) == 1
      assert length(random_messages) == 1
      assert Enum.at(main_messages, 0).content == "Main channel"
      assert Enum.at(random_messages, 0).content == "Random channel"
    end

    test "supports pagination with before parameter" do
      for i <- 1..20 do
        StubChatLog.append("openai", "general", "main", %{
          role: "user",
          content: "Message #{i}",
          timestamp: DateTime.add(~U[2025-10-05 12:00:00Z], i, :second)
        })
      end

      # Fetch first page
      page1 = StubChatLog.fetch("openai", "general", "main", limit: 10)

      # Fetch second page (before first message of page1)
      before_timestamp = Enum.at(page1, 0).timestamp

      page2 =
        StubChatLog.fetch("openai", "general", "main",
          limit: 10,
          before: before_timestamp
        )

      assert length(page1) == 10
      assert length(page2) == 10
      # Page 2 should have older messages
      assert Enum.at(page2, -1).content != Enum.at(page1, 0).content
    end
  end

  describe "append/4" do
    test "stores message with all fields" do
      message = %{
        role: "user",
        content: "Test message",
        timestamp: ~U[2025-10-05 12:00:00Z],
        model: "gpt-4",
        tokens: 150
      }

      :ok = StubChatLog.append("openai", "general", "main", message)

      [stored] = StubChatLog.fetch("openai", "general", "main", limit: 1)

      assert stored.role == "user"
      assert stored.content == "Test message"
      assert stored.timestamp == ~U[2025-10-05 12:00:00Z]
      assert stored.model == "gpt-4"
      assert stored.tokens == 150
    end

    test "generates ID if not provided" do
      message = %{
        role: "user",
        content: "Test",
        timestamp: ~U[2025-10-05 12:00:00Z]
      }

      :ok = StubChatLog.append("openai", "general", "main", message)

      [stored] = StubChatLog.fetch("openai", "general", "main", limit: 1)

      assert stored.id
    end

    test "preserves message ID if provided" do
      message = %{
        id: "custom-id-123",
        role: "user",
        content: "Test",
        timestamp: ~U[2025-10-05 12:00:00Z]
      }

      :ok = StubChatLog.append("openai", "general", "main", message)

      [stored] = StubChatLog.fetch("openai", "general", "main", limit: 1)

      assert stored.id == "custom-id-123"
    end

    test "handles concurrent appends" do
      tasks =
        for i <- 1..100 do
          Task.async(fn ->
            StubChatLog.append("openai", "general", "main", %{
              role: "user",
              content: "Message #{i}",
              timestamp: DateTime.add(~U[2025-10-05 12:00:00Z], i, :millisecond)
            })
          end)
        end

      Enum.each(tasks, &Task.await/1)

      messages = StubChatLog.fetch("openai", "general", "main", limit: 200)

      # All messages stored
      assert length(messages) == 100
    end

    test "returns error for invalid message" do
      assert {:error, :invalid_message} =
               StubChatLog.append(
                 "openai",
                 "general",
                 "main",
                 %{content: "Missing role"}
               )
    end
  end

  describe "count/3" do
    test "returns 0 for empty channel" do
      count = StubChatLog.count("openai", "general", "main")

      assert count == 0
    end

    test "returns accurate count" do
      for i <- 1..15 do
        StubChatLog.append("openai", "general", "main", %{
          role: "user",
          content: "Message #{i}",
          timestamp: DateTime.add(~U[2025-10-05 12:00:00Z], i, :second)
        })
      end

      count = StubChatLog.count("openai", "general", "main")

      assert count == 15
    end

    test "counts are isolated by provider/society/channel" do
      StubChatLog.append("openai", "general", "main", %{
        role: "user",
        content: "Test",
        timestamp: ~U[2025-10-05 12:00:00Z]
      })

      StubChatLog.append("openai", "general", "random", %{
        role: "user",
        content: "Test",
        timestamp: ~U[2025-10-05 12:00:00Z]
      })

      main_count = StubChatLog.count("openai", "general", "main")
      random_count = StubChatLog.count("openai", "general", "random")

      assert main_count == 1
      assert random_count == 1
    end
  end

  describe "delete/4" do
    test "deletes specific message by ID" do
      StubChatLog.append("openai", "general", "main", %{
        id: "msg-1",
        role: "user",
        content: "First",
        timestamp: ~U[2025-10-05 12:00:00Z]
      })

      StubChatLog.append("openai", "general", "main", %{
        id: "msg-2",
        role: "user",
        content: "Second",
        timestamp: ~U[2025-10-05 12:00:01Z]
      })

      :ok = StubChatLog.delete("openai", "general", "main", "msg-1")

      messages = StubChatLog.fetch("openai", "general", "main", limit: 10)

      assert length(messages) == 1
      assert Enum.at(messages, 0).id == "msg-2"
    end

    test "returns error for non-existent message" do
      assert {:error, :not_found} =
               StubChatLog.delete(
                 "openai",
                 "general",
                 "main",
                 "non-existent"
               )
    end
  end

  describe "clear/3" do
    test "clears all messages in channel" do
      for i <- 1..10 do
        StubChatLog.append("openai", "general", "main", %{
          role: "user",
          content: "Message #{i}",
          timestamp: DateTime.add(~U[2025-10-05 12:00:00Z], i, :second)
        })
      end

      :ok = StubChatLog.clear("openai", "general", "main")

      messages = StubChatLog.fetch("openai", "general", "main", limit: 10)

      assert messages == []
    end

    test "only clears specified channel" do
      StubChatLog.append("openai", "general", "main", %{
        role: "user",
        content: "Main",
        timestamp: ~U[2025-10-05 12:00:00Z]
      })

      StubChatLog.append("openai", "general", "random", %{
        role: "user",
        content: "Random",
        timestamp: ~U[2025-10-05 12:00:00Z]
      })

      :ok = StubChatLog.clear("openai", "general", "main")

      main_messages = StubChatLog.fetch("openai", "general", "main", limit: 10)
      random_messages = StubChatLog.fetch("openai", "general", "random", limit: 10)

      assert main_messages == []
      assert length(random_messages) == 1
    end
  end

  describe "search/4" do
    test "finds messages by content" do
      StubChatLog.append("openai", "general", "main", %{
        role: "user",
        content: "Hello world",
        timestamp: ~U[2025-10-05 12:00:00Z]
      })

      StubChatLog.append("openai", "general", "main", %{
        role: "user",
        content: "Goodbye world",
        timestamp: ~U[2025-10-05 12:00:01Z]
      })

      results = StubChatLog.search("openai", "general", "main", query: "Hello")

      assert length(results) == 1
      assert Enum.at(results, 0).content == "Hello world"
    end

    test "search is case-insensitive" do
      StubChatLog.append("openai", "general", "main", %{
        role: "user",
        content: "HELLO WORLD",
        timestamp: ~U[2025-10-05 12:00:00Z]
      })

      results = StubChatLog.search("openai", "general", "main", query: "hello")

      assert length(results) == 1
    end

    test "filters by role" do
      StubChatLog.append("openai", "general", "main", %{
        role: "user",
        content: "User message",
        timestamp: ~U[2025-10-05 12:00:00Z]
      })

      StubChatLog.append("openai", "general", "main", %{
        role: "assistant",
        content: "Assistant message",
        timestamp: ~U[2025-10-05 12:00:01Z]
      })

      user_results = StubChatLog.search("openai", "general", "main", role: "user")
      assistant_results = StubChatLog.search("openai", "general", "main", role: "assistant")

      assert length(user_results) == 1
      assert length(assistant_results) == 1
      assert Enum.at(user_results, 0).role == "user"
      assert Enum.at(assistant_results, 0).role == "assistant"
    end

    test "filters by date range" do
      StubChatLog.append("openai", "general", "main", %{
        role: "user",
        content: "Old message",
        timestamp: ~U[2025-10-01 12:00:00Z]
      })

      StubChatLog.append("openai", "general", "main", %{
        role: "user",
        content: "Recent message",
        timestamp: ~U[2025-10-05 12:00:00Z]
      })

      results = StubChatLog.search("openai", "general", "main", after: ~U[2025-10-03 00:00:00Z])

      assert length(results) == 1
      assert Enum.at(results, 0).content == "Recent message"
    end
  end

  describe "coverage targets" do
    # Target: 100% (behaviour contract)
    # - fetch/4: ✓
    # - append/4: ✓
    # - count/3: ✓
    # - delete/4: ✓
    # - clear/3: ✓
    # - search/4: ✓
  end
end
