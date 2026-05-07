defmodule Prismatic.LLM.MemoryManagerSimpleTest do
  use ExUnit.Case, async: true
  use Prismatic.DataCase

  alias Prismatic.LLM.MemoryManager
  alias Prismatic.Repo
  alias PrismaticCore.Schema.LLM.Agent
  alias PrismaticCore.Schema.LLM.Memory

  setup do
    # Clear any existing data
    Repo.delete_all(Memory)
    Repo.delete_all(Agent)

    # Create a test agent first (required for foreign key constraint)
    agent_id = Ecto.UUID.generate()

    # Insert directly to database using only existing columns
    now = DateTime.utc_now()

    Repo.insert_all("llm_agents", [
      %{
        id: Ecto.UUID.dump!(agent_id),
        name: "Test Agent",
        provider: "openai",
        model: "gpt-4",
        is_active: true,
        memory_policy: %{},
        provider_config: %{},
        inserted_at: now,
        updated_at: now
      }
    ])

    {:ok, agent_id: agent_id}
  end

  describe "Memory Manager Implementation" do
    test "store_memory/3 creates a memory with all required fields", %{agent_id: agent_id} do
      content = "Test memory content"
      metadata = %{priority: :high}

      assert {:ok, memory} = MemoryManager.store_memory(agent_id, content, metadata)
      assert memory.agent_id == agent_id
      assert memory.content == content
      assert memory.metadata == metadata
      assert memory.score > 0.0
      # Default type
      assert memory.memory_type == :long
    end

    test "update_memory_score/2 updates existing memory score", %{agent_id: agent_id} do
      # First create a memory
      {:ok, memory} = create_test_memory(agent_id, "Test content", %{})
      new_score = 0.75

      assert {:ok, result} = MemoryManager.update_memory_score(memory.id, new_score)
      assert result.memory_id == memory.id
      assert result.score == new_score
      assert %DateTime{} = result.updated_at
    end

    test "get_relevant_memories/2 retrieves memories for agent", %{agent_id: agent_id} do
      # Create a memory
      {:ok, _memory} = create_test_memory(agent_id, "Relevant content", %{}, :long, 0.8)

      assert {:ok, memories} = MemoryManager.get_relevant_memories(agent_id, :auto_inject)
      assert length(memories) == 1
      assert hd(memories).content == "Relevant content"
    end

    test "delete_memory/1 removes memory from database", %{agent_id: agent_id} do
      {:ok, memory} = create_test_memory(agent_id, "To be deleted", %{})

      assert :ok = MemoryManager.delete_memory(memory.id)
      refute Repo.get(Memory, memory.id)
    end

    test "validates score range", %{agent_id: agent_id} do
      {:ok, memory} = create_test_memory(agent_id, "Test content", %{})

      # Valid scores
      assert {:ok, _} = MemoryManager.update_memory_score(memory.id, 0.0)
      assert {:ok, _} = MemoryManager.update_memory_score(memory.id, 1.0)
      assert {:ok, _} = MemoryManager.update_memory_score(memory.id, 0.5)

      # Invalid scores
      assert {:error, "Score must be between 0.0 and 1.0"} =
               MemoryManager.update_memory_score(memory.id, 1.5)

      assert {:error, "Score must be between 0.0 and 1.0"} =
               MemoryManager.update_memory_score(memory.id, -0.1)
    end

    test "handles non-existent memory gracefully", %{agent_id: _agent_id} do
      fake_id = Ecto.UUID.generate()

      assert {:error, "Memory with ID " <> ^fake_id <> " not found"} =
               MemoryManager.update_memory_score(fake_id, 0.5)

      assert {:error, "Memory with ID " <> ^fake_id <> " not found"} =
               MemoryManager.delete_memory(fake_id)
    end
  end

  # Helper function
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
