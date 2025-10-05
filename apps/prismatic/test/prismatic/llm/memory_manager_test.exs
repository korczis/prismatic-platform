defmodule Prismatic.LLM.MemoryManagerTest do
  use ExUnit.Case, async: true

  # Simple test without app infrastructure
  # Tests the stub implementation until full implementation is ready

  alias Prismatic.LLM.MemoryManager

  describe "update_memory_score/2" do
    test "updates memory score successfully with valid input" do
      memory_id = "mem-123"
      score = 0.85

      assert {:ok, result} = MemoryManager.update_memory_score(memory_id, score)
      assert result.memory_id == memory_id
      assert result.score == score
      assert %DateTime{} = result.updated_at
    end

    test "accepts integer memory IDs" do
      memory_id = 42
      score = 0.75

      assert {:ok, result} = MemoryManager.update_memory_score(memory_id, score)
      assert result.memory_id == memory_id
      assert result.score == score
    end

    test "accepts score of 0.0" do
      assert {:ok, result} = MemoryManager.update_memory_score("mem-1", 0.0)
      assert result.score == 0.0
    end

    test "accepts score of 1.0" do
      assert {:ok, result} = MemoryManager.update_memory_score("mem-1", 1.0)
      assert result.score == 1.0
    end

    test "accepts integer scores" do
      assert {:ok, result} = MemoryManager.update_memory_score("mem-1", 1)
      assert result.score == 1
    end
  end

  describe "get_relevant_memories/2" do
    test "retrieves empty list for non-existent entity" do
      entity_id = "entity-123"
      mode = :auto_inject

      assert {:ok, memories} = MemoryManager.get_relevant_memories(entity_id, mode)
      assert memories == []
    end

    test "accepts different injection modes" do
      entity_id = "entity-456"

      assert {:ok, []} = MemoryManager.get_relevant_memories(entity_id, :auto_inject)
      assert {:ok, []} = MemoryManager.get_relevant_memories(entity_id, :manual)
      assert {:ok, []} = MemoryManager.get_relevant_memories(entity_id, :disabled)
    end

    test "accepts integer entity IDs" do
      entity_id = 789
      mode = :auto_inject

      assert {:ok, memories} = MemoryManager.get_relevant_memories(entity_id, mode)
      assert is_list(memories)
    end
  end

  describe "store_memory/3" do
    test "stores memory successfully with all parameters" do
      entity_id = "entity-123"
      content = "Important memory content"
      metadata = %{importance: :high, timestamp: DateTime.utc_now()}

      assert {:ok, memory} = MemoryManager.store_memory(entity_id, content, metadata)
      assert memory.entity_id == entity_id
      assert memory.content == content
      assert memory.metadata == metadata
    end

    test "stores memory with default metadata when not provided" do
      entity_id = "entity-456"
      content = "Memory without metadata"

      assert {:ok, memory} = MemoryManager.store_memory(entity_id, content)
      assert memory.entity_id == entity_id
      assert memory.content == content
      assert memory.metadata == %{}
    end

    test "accepts integer entity IDs" do
      entity_id = 123
      content = "Memory for integer ID"

      assert {:ok, memory} = MemoryManager.store_memory(entity_id, content)
      assert memory.entity_id == entity_id
    end
  end

  describe "delete_memory/1" do
    test "deletes memory successfully with string ID" do
      memory_id = "mem-to-delete"

      assert :ok = MemoryManager.delete_memory(memory_id)
    end

    test "deletes memory successfully with integer ID" do
      memory_id = 999

      assert :ok = MemoryManager.delete_memory(memory_id)
    end
  end
end
