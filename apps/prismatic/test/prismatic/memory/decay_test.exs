defmodule Prismatic.Memory.DecayTest do
  use ExUnit.Case, async: true
  use PrismaticCore.DataCase

  alias Prismatic.LLM.MemoryManager
  alias Prismatic.Memory.Decay
  alias Prismatic.Repo
  alias PrismaticCore.Schema.LLM.Memory

  describe "apply_decay/2" do
    test "applies time-based decay to a memory" do
      # Create test memory with known score
      {:ok, memory} =
        create_test_memory(%{
          score: 1.0,
          updated_at: DateTime.utc_now() |> DateTime.add(-24, :hour) |> DateTime.truncate(:second)
        })

      # Apply decay
      {:ok, result} = Decay.apply_decay(memory.id)

      # Score should be reduced due to time factor
      assert result.new_score < result.old_score
      assert result.old_score == 1.0
      assert result.factors.time < 1.0
      assert result.action == :updated
    end

    test "purges memory below minimum threshold" do
      # Create memory with very low score
      {:ok, memory} =
        create_test_memory(%{
          score: 0.05,
          updated_at: DateTime.utc_now() |> DateTime.add(-48, :hour) |> DateTime.truncate(:second)
        })

      # Apply decay with low threshold
      {:ok, result} = Decay.apply_decay(memory.id, min_score: 0.1)

      # Memory should be purged
      assert result.should_purge == true
      assert result.action == :purged

      # Verify memory is deleted
      refute Repo.get(Memory, memory.id)
    end

    test "applies access frequency boost" do
      # Create memory with high access count
      {:ok, memory} =
        create_test_memory(%{
          score: 0.8,
          metadata: %{"access_count" => 50},
          updated_at: DateTime.utc_now() |> DateTime.add(-12, :hour) |> DateTime.truncate(:second)
        })

      {:ok, result} = Decay.apply_decay(memory.id)

      # Access factor should be > 1.0 for frequently accessed memory
      assert result.factors.access > 1.0
      assert result.new_score > 0.0
    end

    test "applies agent importance weighting" do
      # Create memory for high-importance agent
      {:ok, memory} =
        create_test_memory(%{
          score: 0.7,
          metadata: %{"agent_priority" => "critical"},
          updated_at: DateTime.utc_now() |> DateTime.add(-24, :hour) |> DateTime.truncate(:second)
        })

      {:ok, result} = Decay.apply_decay(memory.id)

      # Importance factor should help preserve the memory
      # Critical importance = no decay penalty
      assert result.factors.importance == 1.0
    end

    test "dry run mode returns calculation without applying changes" do
      {:ok, memory} = create_test_memory(%{score: 0.8})

      {:ok, result} = Decay.apply_decay(memory.id, dry_run: true)

      assert result.dry_run == true
      assert Map.has_key?(result, :new_score)
      assert Map.has_key?(result, :factors)

      # Memory should be unchanged
      updated_memory = Repo.get(Memory, memory.id)
      assert updated_memory.score == 0.8
    end

    test "returns error for non-existent memory" do
      {:error, :not_found} = Decay.apply_decay("non-existent-id")
    end

    test "handles custom decay factors" do
      {:ok, memory} = create_test_memory(%{score: 0.8})

      {:ok, result} =
        Decay.apply_decay(memory.id,
          time_factor: 0.9,
          access_factor: 0.95,
          importance_factor: 0.85
        )

      assert result.factors.time == 0.9
      assert result.factors.access == 0.95
      assert result.factors.importance == 0.85
    end
  end

  describe "apply_bulk_decay/2" do
    test "processes multiple memories efficiently" do
      # Create multiple test memories
      memories =
        for i <- 1..10 do
          {:ok, memory} =
            create_test_memory(%{
              score: 0.5 + i * 0.05,
              agent_id: "agent-#{i}",
              updated_at:
                DateTime.utc_now() |> DateTime.add(-i, :hour) |> DateTime.truncate(:second)
            })

          memory
        end

      memory_ids = Enum.map(memories, & &1.id)

      {:ok, result} = Decay.apply_bulk_decay(memory_ids)

      assert result.total == 10
      assert result.successful > 0
      assert result.failed >= 0
      assert result.success_rate >= 0.0 and result.success_rate <= 1.0
      assert is_integer(result.duration_ms)
    end

    test "handles batch processing with custom batch size" do
      memories =
        for i <- 1..25 do
          {:ok, memory} = create_test_memory(%{agent_id: "agent-#{i}"})
          memory
        end

      memory_ids = Enum.map(memories, & &1.id)

      {:ok, result} = Decay.apply_bulk_decay(memory_ids, batch_size: 10)

      assert result.total == 25
      # Should process in 3 batches (10, 10, 5)
    end

    test "handles parallel vs sequential processing" do
      memories =
        for i <- 1..6 do
          {:ok, memory} = create_test_memory(%{agent_id: "agent-#{i}"})
          memory
        end

      memory_ids = Enum.map(memories, & &1.id)

      # Test parallel processing
      {:ok, parallel_result} = Decay.apply_bulk_decay(memory_ids, parallel: true, batch_size: 3)

      # Test sequential processing
      {:ok, sequential_result} =
        Decay.apply_bulk_decay(memory_ids, parallel: false, batch_size: 3)

      assert parallel_result.total == sequential_result.total
    end
  end

  describe "apply_agent_decay/2" do
    test "applies decay to all memories for specific agent" do
      agent_id = "test-agent-#{System.unique_integer([:positive])}"

      # Create memories for the agent
      for i <- 1..5 do
        create_test_memory(%{
          agent_id: agent_id,
          score: 0.5 + i * 0.1,
          updated_at: DateTime.utc_now() |> DateTime.add(-i, :hour) |> DateTime.truncate(:second)
        })
      end

      # Create memories for other agents (should not be affected)
      for i <- 1..3 do
        create_test_memory(%{agent_id: "other-agent-#{i}"})
      end

      {:ok, result} = Decay.apply_agent_decay(agent_id)

      assert result.agent_id == agent_id
      # Only agent's memories processed
      assert result.total == 5
    end
  end

  describe "purge_low_score_memories/1" do
    test "purges memories below score threshold" do
      # Create memories with various scores
      low_score_memories =
        for i <- 1..3 do
          {:ok, memory} = create_test_memory(%{score: 0.05})
          memory
        end

      high_score_memories =
        for i <- 1..3 do
          {:ok, memory} = create_test_memory(%{score: 0.8})
          memory
        end

      {:ok, result} = Decay.purge_low_score_memories(threshold: 0.1)

      assert result.purged == 3
      assert result.threshold == 0.1

      # Verify low score memories were deleted
      for memory <- low_score_memories do
        refute Repo.get(Memory, memory.id)
      end

      # Verify high score memories remain
      for memory <- high_score_memories do
        assert Repo.get(Memory, memory.id)
      end
    end

    test "dry run mode returns count without deleting" do
      for i <- 1..5 do
        create_test_memory(%{score: 0.05})
      end

      {:ok, result} = Decay.purge_low_score_memories(threshold: 0.1, dry_run: true)

      assert result.would_purge == 5
      assert result.threshold == 0.1

      # Verify memories still exist
      count = Repo.aggregate(Memory, :count, :id)
      assert count >= 5
    end

    test "respects age threshold" do
      # Create old low-score memory
      {:ok, old_memory} =
        create_test_memory(%{
          score: 0.05,
          inserted_at:
            DateTime.utc_now() |> DateTime.add(-400, :day) |> DateTime.truncate(:second),
          updated_at: DateTime.utc_now() |> DateTime.add(-400, :day) |> DateTime.truncate(:second)
        })

      # Create recent low-score memory
      {:ok, recent_memory} =
        create_test_memory(%{
          score: 0.05,
          inserted_at: DateTime.utc_now() |> DateTime.truncate(:second),
          updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
        })

      {:ok, result} = Decay.purge_low_score_memories(threshold: 0.1, max_age_days: 365)

      # Only old memory
      assert result.purged == 1

      # Verify old memory deleted, recent memory preserved
      refute Repo.get(Memory, old_memory.id)
      assert Repo.get(Memory, recent_memory.id)
    end

    test "filters by agent when specified" do
      target_agent = "target-agent"
      other_agent = "other-agent"

      # Create low-score memories for both agents
      {:ok, target_memory} = create_test_memory(%{agent_id: target_agent, score: 0.05})
      {:ok, other_memory} = create_test_memory(%{agent_id: other_agent, score: 0.05})

      {:ok, result} = Decay.purge_low_score_memories(threshold: 0.1, agent_id: target_agent)

      assert result.purged == 1

      # Verify only target agent's memory was deleted
      refute Repo.get(Memory, target_memory.id)
      assert Repo.get(Memory, other_memory.id)
    end
  end

  describe "get_statistics/0" do
    test "returns comprehensive memory statistics" do
      # Create test data with various characteristics
      for score <- [0.1, 0.3, 0.5, 0.7, 0.9] do
        create_test_memory(%{score: score})
      end

      {:ok, stats} = Decay.get_statistics()

      assert Map.has_key?(stats, :total_memories)
      assert Map.has_key?(stats, :score_distribution)
      assert Map.has_key?(stats, :age_distribution)
      assert Map.has_key?(stats, :access_patterns)
      assert Map.has_key?(stats, :health_metrics)
      assert Map.has_key?(stats, :timestamp)

      assert stats.total_memories >= 5
      assert is_map(stats.score_distribution)
      assert is_map(stats.health_metrics)
    end

    test "calculates score distribution correctly" do
      # Create memories in different score ranges
      # very_low
      create_test_memory(%{score: 0.1})
      # low
      create_test_memory(%{score: 0.3})
      # medium
      create_test_memory(%{score: 0.5})
      # high
      create_test_memory(%{score: 0.7})
      # very_high
      create_test_memory(%{score: 0.9})

      {:ok, stats} = Decay.get_statistics()

      distribution = stats.score_distribution
      assert distribution["very_low"] >= 1
      assert distribution["low"] >= 1
      assert distribution["medium"] >= 1
      assert distribution["high"] >= 1
      assert distribution["very_high"] >= 1
    end

    test "calculates health metrics" do
      # Create mix of healthy and problematic memories
      for i <- 1..5 do
        # healthy
        create_test_memory(%{score: 0.8})
      end

      for i <- 1..2 do
        # problematic
        create_test_memory(%{score: 0.05})
      end

      {:ok, stats} = Decay.get_statistics()

      health = stats.health_metrics
      assert Map.has_key?(health, :health_score)
      assert Map.has_key?(health, :health_status)
      assert health.health_score >= 0.0 and health.health_score <= 1.0
      assert health.health_status in [:excellent, :good, :fair, :poor, :critical]
    end
  end

  describe "perform_maintenance/1" do
    test "performs comprehensive maintenance operations" do
      # Create test memories requiring maintenance
      for i <- 1..5 do
        create_test_memory(%{
          score: 0.5,
          updated_at: DateTime.utc_now() |> DateTime.add(-2, :hour) |> DateTime.truncate(:second)
        })
      end

      # Add low-score memory for purging
      create_test_memory(%{score: 0.05})

      {:ok, result} = Decay.perform_maintenance()

      assert Map.has_key?(result, :decay)
      assert Map.has_key?(result, :purge)
      assert Map.has_key?(result, :statistics)
      assert Map.has_key?(result, :duration_ms)
      assert is_integer(result.duration_ms)
    end

    test "respects maintenance options" do
      {:ok, result} = Decay.perform_maintenance(auto_decay: false, auto_purge: true)

      refute Map.has_key?(result, :decay)
      assert Map.has_key?(result, :purge)
    end
  end

  # Property-based tests using ExUnitProperties
  describe "property-based tests" do
    @tag :property
    test "decay always produces valid scores" do
      # This would use ExUnitProperties in a real implementation
      # For now, we'll do a simplified version

      for _i <- 1..50 do
        score = :rand.uniform()
        days_old = :rand.uniform(100)

        # Create memory with random characteristics
        {:ok, memory} =
          create_test_memory(%{
            score: score,
            updated_at:
              DateTime.utc_now()
              |> DateTime.add(-days_old, :day)
              |> DateTime.truncate(:second)
          })

        {:ok, result} = Decay.apply_decay(memory.id, dry_run: true)

        # Properties that should always hold
        assert result.new_score >= 0.0
        assert result.new_score <= 1.0
        assert result.factors.time > 0.0
        assert result.factors.time <= 1.0
        # Access factor should be >= 1
        assert result.factors.access >= 1.0
        assert result.factors.importance > 0.0
        assert result.factors.importance <= 1.0
      end
    end
  end

  ## Test Helpers

  defp create_test_memory(attrs \\ %{}) do
    default_attrs = %{
      agent_id: "test-agent-#{System.unique_integer([:positive])}",
      session_id: "test-session-#{System.unique_integer([:positive])}",
      memory_type: :long,
      content: "Test memory content",
      metadata: %{},
      score: 0.5,
      inserted_at: DateTime.utc_now() |> DateTime.truncate(:second),
      updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    final_attrs = Map.merge(default_attrs, attrs)

    # Use MemoryManager to create memory (ensures proper validation)
    MemoryManager.store_memory(
      final_attrs.agent_id,
      final_attrs.content,
      Map.merge(final_attrs.metadata, %{type: final_attrs.memory_type})
    )
  end
end
