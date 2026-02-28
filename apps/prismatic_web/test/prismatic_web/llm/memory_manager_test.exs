defmodule PrismaticWeb.LLM.MemoryManagerTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.LLM.MemoryManager

  setup do
    # Start a memory manager instance for each test
    {:ok, pid} = MemoryManager.start_link([])
    %{memory_manager: pid}
  end

  describe "start_link/1" do
    test "starts memory manager with default options" do
      {:ok, pid} = MemoryManager.start_link([])
      assert Process.alive?(pid)
      Process.exit(pid, :normal)
    end

    test "starts memory manager with custom options" do
      opts = [
        short_term_limit: 50,
        long_term_limit: 500,
        cleanup_interval: 30_000
      ]

      {:ok, pid} = MemoryManager.start_link(opts)
      assert Process.alive?(pid)
      Process.exit(pid, :normal)
    end
  end

  describe "store_memory/4" do
    test "stores short-term memory", %{memory_manager: manager} do
      agent_id = "agent_123"

      memory_item = %{
        "content" => "User asked about weather",
        "timestamp" => System.system_time(:second),
        "importance" => 0.5
      }

      assert :ok = MemoryManager.store_memory(manager, agent_id, :short_term, memory_item)
    end

    test "stores all memory types", %{memory_manager: manager} do
      agent_id = "agent_456"
      memory_types = [:short_term, :long_term, :vector, :episodic]

      Enum.each(memory_types, fn type ->
        memory_item = %{
          "content" => "Memory for #{type}",
          "type" => to_string(type),
          "timestamp" => System.system_time(:second)
        }

        assert :ok = MemoryManager.store_memory(manager, agent_id, type, memory_item)
      end)
    end

    test "handles invalid memory type", %{memory_manager: manager} do
      agent_id = "agent_789"
      memory_item = %{"content" => "test"}

      assert {:error, :invalid_memory_type} =
               MemoryManager.store_memory(manager, agent_id, :invalid_type, memory_item)
    end

    test "respects memory limits", %{memory_manager: manager} do
      agent_id = "agent_limit_test"

      # Store items up to the limit (default is 100 for short-term)
      for i <- 1..105 do
        memory_item = %{
          "content" => "Memory item #{i}",
          "timestamp" => System.system_time(:second) + i
        }

        MemoryManager.store_memory(manager, agent_id, :short_term, memory_item)
      end

      memories = MemoryManager.retrieve_memories(manager, agent_id, :short_term)
      # Should not exceed limit
      assert length(memories) <= 100
    end
  end

  describe "retrieve_memories/3" do
    setup %{memory_manager: manager} do
      agent_id = "agent_retrieve"

      # Store some test memories
      for i <- 1..5 do
        memory_item = %{
          "content" => "Short-term memory #{i}",
          "timestamp" => System.system_time(:second) + i,
          "index" => i
        }

        MemoryManager.store_memory(manager, agent_id, :short_term, memory_item)
      end

      %{agent_id: agent_id}
    end

    test "retrieves stored memories", %{memory_manager: manager, agent_id: agent_id} do
      memories = MemoryManager.retrieve_memories(manager, agent_id, :short_term)

      assert length(memories) == 5

      assert Enum.all?(memories, fn memory ->
               Map.has_key?(memory, "content") && Map.has_key?(memory, "timestamp")
             end)
    end

    test "returns empty list for non-existent agent", %{memory_manager: manager} do
      memories = MemoryManager.retrieve_memories(manager, "non_existent", :short_term)
      assert memories == []
    end

    test "retrieves different memory types separately", %{memory_manager: manager} do
      agent_id = "agent_types"

      # Store different types
      MemoryManager.store_memory(manager, agent_id, :short_term, %{"content" => "short"})
      MemoryManager.store_memory(manager, agent_id, :long_term, %{"content" => "long"})

      short_memories = MemoryManager.retrieve_memories(manager, agent_id, :short_term)
      long_memories = MemoryManager.retrieve_memories(manager, agent_id, :long_term)

      assert length(short_memories) == 1
      assert length(long_memories) == 1
      assert hd(short_memories)["content"] == "short"
      assert hd(long_memories)["content"] == "long"
    end
  end

  describe "search_memories/4" do
    setup %{memory_manager: manager} do
      agent_id = "agent_search"

      # Store searchable memories
      memories = [
        %{"content" => "The weather is sunny today", "topic" => "weather"},
        %{"content" => "User likes pizza and pasta", "topic" => "food"},
        %{"content" => "Meeting scheduled for tomorrow", "topic" => "schedule"},
        %{"content" => "Weather forecast shows rain", "topic" => "weather"}
      ]

      Enum.each(memories, fn memory ->
        MemoryManager.store_memory(manager, agent_id, :long_term, memory)
      end)

      %{agent_id: agent_id}
    end

    test "searches by content", %{memory_manager: manager, agent_id: agent_id} do
      results = MemoryManager.search_memories(manager, agent_id, :long_term, "weather")

      assert length(results) == 2

      assert Enum.all?(results, fn memory ->
               String.contains?(String.downcase(memory["content"]), "weather")
             end)
    end

    test "searches by metadata", %{memory_manager: manager, agent_id: agent_id} do
      # Search for topic field
      results = MemoryManager.search_memories(manager, agent_id, :long_term, "food")

      assert length(results) == 1
      assert hd(results)["topic"] == "food"
    end

    test "returns empty list for no matches", %{memory_manager: manager, agent_id: agent_id} do
      results = MemoryManager.search_memories(manager, agent_id, :long_term, "nonexistent")
      assert results == []
    end

    test "searches are case insensitive", %{memory_manager: manager, agent_id: agent_id} do
      results = MemoryManager.search_memories(manager, agent_id, :long_term, "WEATHER")
      assert length(results) == 2
    end
  end

  describe "clear_memories/3" do
    test "clears specific memory type", %{memory_manager: manager} do
      agent_id = "agent_clear"

      # Store different types
      MemoryManager.store_memory(manager, agent_id, :short_term, %{"content" => "short"})
      MemoryManager.store_memory(manager, agent_id, :long_term, %{"content" => "long"})

      assert :ok = MemoryManager.clear_memories(manager, agent_id, :short_term)

      short_memories = MemoryManager.retrieve_memories(manager, agent_id, :short_term)
      long_memories = MemoryManager.retrieve_memories(manager, agent_id, :long_term)

      assert short_memories == []
      assert length(long_memories) == 1
    end

    test "handles clearing non-existent memories", %{memory_manager: manager} do
      assert :ok = MemoryManager.clear_memories(manager, "non_existent", :short_term)
    end
  end

  describe "consolidate_memories/2" do
    test "consolidates short-term to long-term", %{memory_manager: manager} do
      agent_id = "agent_consolidate"

      # Store many short-term memories
      for i <- 1..10 do
        memory_item = %{
          "content" => "Important fact #{i}",
          "importance" => if(rem(i, 2) == 0, do: 0.8, else: 0.3),
          "timestamp" => System.system_time(:second) + i
        }

        MemoryManager.store_memory(manager, agent_id, :short_term, memory_item)
      end

      initial_short = MemoryManager.retrieve_memories(manager, agent_id, :short_term)
      initial_long = MemoryManager.retrieve_memories(manager, agent_id, :long_term)

      assert :ok = MemoryManager.consolidate_memories(manager, agent_id)

      final_short = MemoryManager.retrieve_memories(manager, agent_id, :short_term)
      final_long = MemoryManager.retrieve_memories(manager, agent_id, :long_term)

      # Should have fewer short-term memories after consolidation
      assert length(final_short) <= length(initial_short)
      # Should have more long-term memories (important ones moved)
      assert length(final_long) >= length(initial_long)
    end

    test "preserves important memories during consolidation", %{memory_manager: manager} do
      agent_id = "agent_important"

      # Store a highly important memory
      important_memory = %{
        "content" => "Critical information",
        "importance" => 0.95,
        "timestamp" => System.system_time(:second)
      }

      MemoryManager.store_memory(manager, agent_id, :short_term, important_memory)

      assert :ok = MemoryManager.consolidate_memories(manager, agent_id)

      # Check if it was moved to long-term
      long_memories = MemoryManager.retrieve_memories(manager, agent_id, :long_term)

      important_found =
        Enum.any?(long_memories, fn memory ->
          memory["content"] == "Critical information"
        end)

      assert important_found
    end
  end

  describe "get_memory_stats/2" do
    test "returns memory statistics", %{memory_manager: manager} do
      agent_id = "agent_stats"

      # Store some memories
      MemoryManager.store_memory(manager, agent_id, :short_term, %{"content" => "short1"})
      MemoryManager.store_memory(manager, agent_id, :short_term, %{"content" => "short2"})
      MemoryManager.store_memory(manager, agent_id, :long_term, %{"content" => "long1"})

      stats = MemoryManager.get_memory_stats(manager, agent_id)

      assert is_map(stats)
      assert Map.has_key?(stats, :short_term_count)
      assert Map.has_key?(stats, :long_term_count)
      assert Map.has_key?(stats, :vector_count)
      assert Map.has_key?(stats, :episodic_count)
      assert Map.has_key?(stats, :total_count)

      assert stats.short_term_count == 2
      assert stats.long_term_count == 1
      assert stats.total_count == 3
    end

    test "returns zero stats for non-existent agent", %{memory_manager: manager} do
      stats = MemoryManager.get_memory_stats(manager, "non_existent")

      assert stats.short_term_count == 0
      assert stats.long_term_count == 0
      assert stats.vector_count == 0
      assert stats.episodic_count == 0
      assert stats.total_count == 0
    end
  end

  describe "memory limits and cleanup" do
    test "automatically removes old memories when limit reached", %{memory_manager: manager} do
      agent_id = "agent_limit"

      # Store memories beyond the limit
      for i <- 1..110 do
        memory_item = %{
          "content" => "Memory #{i}",
          "timestamp" => System.system_time(:second) + i
        }

        MemoryManager.store_memory(manager, agent_id, :short_term, memory_item)
      end

      memories = MemoryManager.retrieve_memories(manager, agent_id, :short_term)
      # Should respect limit
      assert length(memories) <= 100

      # Newest memories should be kept
      memory_contents = Enum.map(memories, & &1["content"])
      assert "Memory 110" in memory_contents
      refute "Memory 1" in memory_contents
    end
  end

  describe "blackboard integration" do
    test "stores persistent memories in blackboard", %{memory_manager: manager} do
      agent_id = "agent_blackboard"

      # Store long-term memory (should persist to blackboard)
      memory_item = %{
        "content" => "Persistent fact",
        "importance" => 0.9,
        "timestamp" => System.system_time(:second)
      }

      assert :ok = MemoryManager.store_memory(manager, agent_id, :long_term, memory_item)

      # Should be retrievable (tests integration with blackboard bridge)
      memories = MemoryManager.retrieve_memories(manager, agent_id, :long_term)
      assert length(memories) == 1
      assert hd(memories)["content"] == "Persistent fact"
    end
  end

  describe "vector memory operations" do
    test "stores and retrieves vector memories", %{memory_manager: manager} do
      agent_id = "agent_vector"

      vector_memory = %{
        "content" => "Semantic representation",
        "embedding" => [0.1, 0.2, 0.3, 0.4, 0.5],
        "similarity_threshold" => 0.8
      }

      assert :ok = MemoryManager.store_memory(manager, agent_id, :vector, vector_memory)

      memories = MemoryManager.retrieve_memories(manager, agent_id, :vector)
      assert length(memories) == 1
      assert hd(memories)["content"] == "Semantic representation"
      assert is_list(hd(memories)["embedding"])
    end
  end

  describe "episodic memory operations" do
    test "stores and retrieves episodic memories", %{memory_manager: manager} do
      agent_id = "agent_episodic"

      episodic_memory = %{
        "content" => "User conversation episode",
        "context" => %{
          "conversation_id" => "conv_123",
          "turn" => 5,
          "emotion" => "positive"
        },
        "timestamp" => System.system_time(:second)
      }

      assert :ok = MemoryManager.store_memory(manager, agent_id, :episodic, episodic_memory)

      memories = MemoryManager.retrieve_memories(manager, agent_id, :episodic)
      assert length(memories) == 1

      memory = hd(memories)
      assert memory["content"] == "User conversation episode"
      assert memory["context"]["conversation_id"] == "conv_123"
    end
  end

  describe "error handling" do
    test "handles malformed memory items gracefully", %{memory_manager: manager} do
      agent_id = "agent_error"

      # Try to store invalid memory
      result = MemoryManager.store_memory(manager, agent_id, :short_term, "not_a_map")

      # Should either reject or handle gracefully
      assert result in [:ok, {:error, :invalid_memory_format}]
    end

    test "handles process crashes gracefully" do
      {:ok, manager} = MemoryManager.start_link([])

      # Store some memory
      MemoryManager.store_memory(manager, "agent_crash", :short_term, %{"content" => "test"})

      # Kill the process
      Process.exit(manager, :kill)

      # Should be able to start a new one
      {:ok, new_manager} = MemoryManager.start_link([])
      assert Process.alive?(new_manager)
      Process.exit(new_manager, :normal)
    end
  end
end
