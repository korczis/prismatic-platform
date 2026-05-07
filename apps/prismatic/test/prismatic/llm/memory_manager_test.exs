defmodule Prismatic.LLM.MemoryManagerTest do
  use ExUnit.Case, async: true
  use Prismatic.DataCase

  alias Prismatic.LLM.MemoryManager
  alias Prismatic.Repo
  alias PrismaticCore.Schema.LLM.Memory

  setup do
    agent_id = Ecto.UUID.generate()
    {:ok, agent_id: agent_id}
  end

  describe "update_memory_score/2" do
    test "updates memory score successfully with existing memory", %{agent_id: agent_id} do
      # Create a memory first
      {:ok, memory} = create_test_memory(agent_id, "Test content", %{})
      new_score = 0.85

      assert {:ok, result} = MemoryManager.update_memory_score(memory.id, new_score)
      assert result.memory_id == memory.id
      assert result.score == new_score
      assert %DateTime{} = result.updated_at
      # score >= 0.8
      assert result.consolidation_triggered == true
    end

    test "triggers consolidation for high scores", %{agent_id: agent_id} do
      {:ok, memory} = create_test_memory(agent_id, "Important content", %{})

      assert {:ok, result} = MemoryManager.update_memory_score(memory.id, 0.9)
      assert result.consolidation_triggered == true
    end

    test "does not trigger consolidation for low scores", %{agent_id: agent_id} do
      {:ok, memory} = create_test_memory(agent_id, "Regular content", %{})

      assert {:ok, result} = MemoryManager.update_memory_score(memory.id, 0.5)
      assert result.consolidation_triggered == false
    end

    test "returns error for invalid score", %{agent_id: agent_id} do
      {:ok, memory} = create_test_memory(agent_id, "Test content", %{})

      assert {:error, "Score must be between 0.0 and 1.0"} =
               MemoryManager.update_memory_score(memory.id, 1.5)

      assert {:error, "Score must be between 0.0 and 1.0"} =
               MemoryManager.update_memory_score(memory.id, -0.1)
    end

    test "returns error for non-existent memory", %{agent_id: _agent_id} do
      fake_id = Ecto.UUID.generate()

      assert {:error, "Memory with ID " <> ^fake_id <> " not found"} =
               MemoryManager.update_memory_score(fake_id, 0.5)
    end

    test "accepts boundary scores", %{agent_id: agent_id} do
      {:ok, memory1} = create_test_memory(agent_id, "Min score", %{})
      {:ok, memory2} = create_test_memory(agent_id, "Max score", %{})

      assert {:ok, result1} = MemoryManager.update_memory_score(memory1.id, 0.0)
      assert result1.score == 0.0

      assert {:ok, result2} = MemoryManager.update_memory_score(memory2.id, 1.0)
      assert result2.score == 1.0
    end
  end

  describe "get_relevant_memories/2" do
    test "retrieves empty list for non-existent entity" do
      entity_id = "non-existent-entity"
      mode = :auto_inject

      assert {:ok, memories} = MemoryManager.get_relevant_memories(entity_id, mode)
      assert memories == []
    end

    test "retrieves memories ordered by score and updated_at" do
      # Create memories with different scores
      {:ok, memory1} = create_test_memory(@agent_id, "Low score content", %{}, :long, 0.3)
      {:ok, memory2} = create_test_memory(@agent_id, "High score content", %{}, :long, 0.9)
      {:ok, memory3} = create_test_memory(@agent_id, "Medium score content", %{}, :long, 0.6)

      assert {:ok, memories} = MemoryManager.get_relevant_memories(@agent_id, :auto_inject)

      # Should be ordered by score descending
      assert length(memories) == 3
      assert Enum.at(memories, 0).score == 0.9
      assert Enum.at(memories, 1).score == 0.6
      assert Enum.at(memories, 2).score == 0.3
    end

    test "filters by mode - auto_inject only returns long and vector memories" do
      {:ok, _short_memory} = create_test_memory(@agent_id, "Short term", %{}, :short, 0.8)
      {:ok, _long_memory} = create_test_memory(@agent_id, "Long term", %{}, :long, 0.8)
      {:ok, _vector_memory} = create_test_memory(@agent_id, "Vector", %{}, :vector, 0.8)
      {:ok, _episodic_memory} = create_test_memory(@agent_id, "Episodic", %{}, :episodic, 0.8)

      assert {:ok, memories} = MemoryManager.get_relevant_memories(@agent_id, :auto_inject)

      # Should only return long and vector types
      memory_types = Enum.map(memories, & &1.memory_type)
      assert :long in memory_types
      assert :vector in memory_types
      refute :short in memory_types
      refute :episodic in memory_types
    end

    test "filters by mode - manual only returns short and episodic memories" do
      {:ok, _short_memory} = create_test_memory(@agent_id, "Short term", %{}, :short, 0.8)
      {:ok, _long_memory} = create_test_memory(@agent_id, "Long term", %{}, :long, 0.8)
      {:ok, _episodic_memory} = create_test_memory(@agent_id, "Episodic", %{}, :episodic, 0.8)

      assert {:ok, memories} = MemoryManager.get_relevant_memories(@agent_id, :manual)

      memory_types = Enum.map(memories, & &1.memory_type)
      assert :short in memory_types
      assert :episodic in memory_types
      refute :long in memory_types
    end

    test "excludes expired memories" do
      past_time = DateTime.add(DateTime.utc_now(), -3600, :second)

      # Create expired memory
      expired_memory = %Memory{
        agent_id: @agent_id,
        memory_type: :episodic,
        content: "Expired content",
        score: 0.8,
        expires_at: past_time
      }

      {:ok, _expired} = Repo.insert(expired_memory)
      {:ok, _valid} = create_test_memory(@agent_id, "Valid content", %{}, :long, 0.8)

      assert {:ok, memories} = MemoryManager.get_relevant_memories(@agent_id, :auto_inject)

      # Should only return non-expired memory
      assert length(memories) == 1
      assert hd(memories).content == "Valid content"
    end
  end

  describe "store_memory/3" do
    test "stores memory successfully with all parameters" do
      entity_id = @agent_id
      content = "Important memory content"
      metadata = %{importance: :high, timestamp: DateTime.utc_now()}

      assert {:ok, memory} = MemoryManager.store_memory(entity_id, content, metadata)
      assert memory.agent_id == entity_id
      assert memory.content == content
      assert memory.metadata == metadata
      # Should calculate initial score
      assert memory.score > 0.0
    end

    test "stores memory with default metadata when not provided" do
      content = "Memory without metadata"

      assert {:ok, memory} = MemoryManager.store_memory(@agent_id, content)
      assert memory.agent_id == @agent_id
      assert memory.content == content
      assert memory.metadata == %{}
    end

    test "calculates initial score based on content length" do
      # Short content should get lower score
      assert {:ok, short_memory} = MemoryManager.store_memory(@agent_id, "Short")
      assert short_memory.score == 0.4

      # Medium content should get medium score
      medium_content = String.duplicate("Medium length content for testing. ", 3)
      assert {:ok, medium_memory} = MemoryManager.store_memory(@agent_id, medium_content)
      assert medium_memory.score == 0.6

      # Long content should get higher score
      long_content =
        String.duplicate("This is a very long content that should get a high score. ", 10)

      assert {:ok, long_memory} = MemoryManager.store_memory(@agent_id, long_content)
      assert long_memory.score == 0.8
    end

    test "applies priority boost to score" do
      content = "Regular content"

      # Normal priority
      assert {:ok, normal_memory} =
               MemoryManager.store_memory(@agent_id, content, %{priority: :normal})

      normal_score = normal_memory.score

      # High priority should boost score
      assert {:ok, high_memory} =
               MemoryManager.store_memory(@agent_id, content, %{priority: :high})

      assert high_memory.score == normal_score + 0.2

      # Critical priority should boost score more
      assert {:ok, critical_memory} =
               MemoryManager.store_memory(@agent_id, content, %{priority: :critical})

      assert critical_memory.score == normal_score + 0.3
    end

    test "determines memory type correctly" do
      # Type specified explicitly
      assert {:ok, memory1} = MemoryManager.store_memory(@agent_id, "Content", %{type: :vector})
      assert memory1.memory_type == :vector

      # Session ID provided -> short term
      assert {:ok, memory2} =
               MemoryManager.store_memory(@agent_id, "Content", %{session_id: "session-123"})

      assert memory2.memory_type == :short

      # Embedding provided -> vector
      assert {:ok, memory3} =
               MemoryManager.store_memory(@agent_id, "Content", %{embedding: [0.1, 0.2, 0.3]})

      assert memory3.memory_type == :vector

      # Default -> long term
      assert {:ok, memory4} = MemoryManager.store_memory(@agent_id, "Content", %{})
      assert memory4.memory_type == :long
    end

    test "returns validation error for invalid data" do
      # Empty content should fail
      assert {:error, {:validation_failed, errors}} =
               MemoryManager.store_memory(@agent_id, "", %{})

      assert is_map(errors)
    end
  end

  describe "delete_memory/1" do
    test "deletes memory successfully" do
      {:ok, memory} = create_test_memory(@agent_id, "To be deleted", %{})

      assert :ok = MemoryManager.delete_memory(memory.id)

      # Verify memory is deleted
      refute Repo.get(Memory, memory.id)
    end

    test "returns error for non-existent memory" do
      fake_id = Ecto.UUID.generate()

      assert {:error, "Memory with ID " <> ^fake_id <> " not found"} =
               MemoryManager.delete_memory(fake_id)
    end
  end

  # Helper functions
  defp create_test_memory(agent_id, content, metadata, memory_type \\ :long, score \\ 0.5) do
    attrs = %{
      agent_id: agent_id,
      memory_type: memory_type,
      content: content,
      metadata: metadata,
      score: score
    }

    changeset = Memory.changeset(%Memory{}, attrs)
    Repo.insert(changeset)
  end
end
