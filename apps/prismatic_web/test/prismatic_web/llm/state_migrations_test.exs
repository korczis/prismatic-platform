defmodule PrismaticWeb.LLM.StateMigrationsTest do
  @moduledoc """
  Property-based tests for LLM module state migrations.

  Tests ChatSession, Orchestrator, and MemoryManager code_change/3 callbacks.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticWeb.LLM.ChatSession
  alias PrismaticWeb.LLM.MemoryManager
  alias PrismaticWeb.LLM.Orchestrator

  describe "ChatSession PID cleanup migrations" do
    property "PID cleanup always sets PIDs to nil" do
      check all(
              conversation_id <- string(:alphanumeric, min_length: 1),
              status <- member_of([:idle, :streaming]),
              accumulated_content <- string(:printable)
            ) do
        # Create state with PIDs
        original_state = %{
          conversation_id: conversation_id,
          live_view_pid: self(),
          status: status,
          current_run: nil,
          current_stream: self(),
          accumulated_content: accumulated_content,
          thread_id: "thread-123",
          user_turn_id: "user-456",
          assistant_turn_id: "assistant-789"
        }

        # Perform migration
        {:ok, migrated_state} = ChatSession.code_change("1.1.0", original_state, nil)

        # Verify PIDs cleared
        assert migrated_state.live_view_pid == nil
        assert migrated_state.current_stream == nil

        # Verify other state preserved
        assert migrated_state.conversation_id == conversation_id
        assert migrated_state.thread_id == "thread-123"
      end
    end

    test "streaming session gracefully interrupted during migration" do
      state = %{
        conversation_id: "conv-123",
        live_view_pid: self(),
        status: :streaming,
        current_run: %{id: "run-456"},
        current_stream: self(),
        accumulated_content: "Partial response...",
        thread_id: "thread-789",
        user_turn_id: "user-001",
        assistant_turn_id: "assistant-002"
      }

      {:ok, migrated_state} = ChatSession.code_change("1.1.0", state, nil)

      # Verify streaming interrupted
      assert migrated_state.status == :idle
      assert migrated_state.current_run == nil
      assert migrated_state.accumulated_content == ""

      # Verify PIDs cleared
      assert migrated_state.live_view_pid == nil
      assert migrated_state.current_stream == nil

      # Verify new fields added
      assert Map.has_key?(migrated_state, :message_count)
      assert Map.has_key?(migrated_state, :total_tokens_used)
      assert Map.has_key?(migrated_state, :session_metadata)
    end

    test "idle session migration preserves state" do
      state = %{
        conversation_id: "conv-999",
        live_view_pid: nil,
        status: :idle,
        current_run: nil,
        current_stream: nil,
        accumulated_content: "",
        thread_id: "thread-999",
        user_turn_id: nil,
        assistant_turn_id: nil
      }

      {:ok, migrated_state} = ChatSession.code_change("1.1.0", state, nil)

      # Should preserve idle state
      assert migrated_state.status == :idle
      assert migrated_state.thread_id == "thread-999"
    end
  end

  describe "Orchestrator queue migrations" do
    property "request queue migration preserves all requests" do
      check all(
              requests <-
                list_of(
                  fixed_map(%{
                    id: string(:alphanumeric),
                    provider: member_of([:openai, :anthropic, :ollama]),
                    model: string(:alphanumeric),
                    priority: member_of([:low, :normal, :high, :critical])
                  }),
                  max_length: 50
                )
            ) do
        original_queue = :queue.from_list(requests)

        state = %{
          providers: %{openai: nil, anthropic: nil},
          request_queue: original_queue,
          active_requests: %{},
          circuit_breakers: %{},
          metrics: %{},
          config: %{}
        }

        {:ok, migrated_state} = Orchestrator.code_change("1.1.0", state, nil)

        # Verify all requests preserved
        migrated_requests = :queue.to_list(migrated_state.request_queue)
        assert length(migrated_requests) == length(requests)

        # Verify new fields added
        Enum.each(migrated_requests, fn req ->
          assert Map.has_key?(req, :timeout_ms)
          assert Map.has_key?(req, :retry_count)
          assert Map.has_key?(req, :metadata)
        end)
      end
    end

    test "priority queue migration groups by priority" do
      requests = [
        %{id: "req-1", priority: :critical},
        %{id: "req-2", priority: :normal},
        %{id: "req-3", priority: :high},
        %{id: "req-4", priority: :normal},
        %{id: "req-5", priority: :low}
      ]

      original_queue = :queue.from_list(requests)

      state = %{
        providers: %{},
        request_queue: original_queue,
        active_requests: %{},
        circuit_breakers: %{},
        metrics: %{},
        config: %{}
      }

      # Migrate to priority queue structure (v1.2.0)
      {:ok, migrated_state} = Orchestrator.code_change("1.2.0", state, nil)

      # Should now have map of priority queues
      assert is_map(migrated_state.request_queue)
      assert Map.has_key?(migrated_state.request_queue, :critical)
      assert Map.has_key?(migrated_state.request_queue, :high)
      assert Map.has_key?(migrated_state.request_queue, :normal)
      assert Map.has_key?(migrated_state.request_queue, :low)

      # Verify correct grouping
      critical_count = :queue.len(migrated_state.request_queue[:critical])
      normal_count = :queue.len(migrated_state.request_queue[:normal])
      high_count = :queue.len(migrated_state.request_queue[:high])
      low_count = :queue.len(migrated_state.request_queue[:low])

      assert critical_count == 1
      assert normal_count == 2
      assert high_count == 1
      assert low_count == 1
    end

    property "circuit breakers enhanced with new fields" do
      check all(
              circuit_breakers <-
                map_of(
                  member_of([:openai, :anthropic, :ollama]),
                  fixed_map(%{
                    state: member_of([:closed, :open, :half_open]),
                    failures: integer(0..100),
                    last_failure: one_of([constant(nil), integer()])
                  }),
                  max_length: 5
                )
            ) do
        state = %{
          providers: %{},
          request_queue: :queue.new(),
          active_requests: %{},
          circuit_breakers: circuit_breakers,
          metrics: %{},
          config: %{}
        }

        {:ok, migrated_state} = Orchestrator.code_change("1.1.0", state, nil)

        # Verify all circuit breakers have new fields
        Enum.each(migrated_state.circuit_breakers, fn {_provider, breaker} ->
          assert Map.has_key?(breaker, :consecutive_successes)
          assert Map.has_key?(breaker, :last_success)
          assert Map.has_key?(breaker, :half_open_timeout)
        end)
      end
    end
  end

  describe "MemoryManager ETS and queue migrations" do
    setup do
      table = :ets.new(:test_memories, [:set, :public, read_concurrency: true])
      on_exit(fn -> :ets.delete(table) end)
      %{table: table}
    end

    property "memory items get new fields during migration", %{table: table} do
      check all(
              memories <-
                list_of(
                  {string(:alphanumeric),
                   fixed_map(%{
                     id: string(:alphanumeric),
                     agent_id: string(:alphanumeric),
                     type: member_of([:short_term, :long_term, :vector, :episodic]),
                     content: term(),
                     importance: float(min: 0.0, max: 1.0),
                     created_at: integer(),
                     expires_at: one_of([constant(nil), integer()]),
                     metadata: map_of(atom(:alphanumeric), term())
                   })},
                  max_length: 100
                )
            ) do
        # Clear and populate table
        :ets.delete_all_objects(table)
        Enum.each(memories, fn {key, value} -> :ets.insert(table, {key, value}) end)

        state = %{
          short_term_memories: table,
          agent_configs: %{},
          consolidation_queue: [],
          metrics: %{}
        }

        {:ok, _migrated_state} = MemoryManager.code_change("1.1.0", state, nil)

        # Verify all memories have new fields
        :ets.foldl(
          fn {_key, memory}, acc ->
            assert Map.has_key?(memory, :access_count)
            assert Map.has_key?(memory, :last_accessed)
            assert Map.has_key?(memory, :tags)
            acc
          end,
          nil,
          table
        )
      end
    end

    test "agent configs enhanced with retention settings", %{table: _table} do
      agent_configs = %{
        "agent-1" => %{
          short_term_capacity: 100,
          long_term_enabled: true
        },
        "agent-2" => %{
          short_term_capacity: 50,
          long_term_enabled: false
        }
      }

      state = %{
        short_term_memories: nil,
        agent_configs: agent_configs,
        consolidation_queue: [],
        metrics: %{}
      }

      {:ok, migrated_state} = MemoryManager.code_change("1.1.0", state, nil)

      # Verify all configs have new fields
      Enum.each(migrated_state.agent_configs, fn {_agent_id, config} ->
        assert Map.has_key?(config, :memory_retention_days)
        assert Map.has_key?(config, :auto_consolidate)
        assert Map.has_key?(config, :max_vector_memories)
      end)
    end

    test "consolidation queue items get priority", %{table: _table} do
      consolidation_queue = [
        %{memory_id: "mem-1", agent_id: "agent-1"},
        %{memory_id: "mem-2", agent_id: "agent-2"}
      ]

      state = %{
        short_term_memories: nil,
        agent_configs: %{},
        consolidation_queue: consolidation_queue,
        metrics: %{}
      }

      {:ok, migrated_state} = MemoryManager.code_change("1.1.0", state, nil)

      # Verify all items have priority
      Enum.each(migrated_state.consolidation_queue, fn item ->
        assert Map.has_key?(item, :priority)
      end)
    end
  end

  describe "migration error handling" do
    test "ChatSession handles corrupt state gracefully" do
      corrupt_state = %{
        conversation_id: "conv-corrupt",
        # Missing required fields
        status: :unknown_status
      }

      # Should not crash, use default migration
      {:ok, result} = ChatSession.code_change("unknown_version", corrupt_state, nil)

      # Should at least clear PIDs
      assert result.live_view_pid == nil
      assert result.current_stream == nil
    end

    test "Orchestrator handles non-queue request_queue" do
      state = %{
        providers: %{},
        request_queue: :not_a_queue,
        active_requests: %{},
        circuit_breakers: %{},
        metrics: %{},
        config: %{}
      }

      # Should handle gracefully
      {:ok, result} = Orchestrator.code_change("unknown_version", state, nil)

      # Should create new empty queue
      assert :queue.is_empty(result.request_queue) || is_map(result.request_queue)
    end
  end

  describe "migration idempotency" do
    test "running same migration twice is safe" do
      state = %{
        conversation_id: "conv-123",
        live_view_pid: self(),
        status: :idle,
        current_run: nil,
        current_stream: nil,
        accumulated_content: "",
        thread_id: "thread-123",
        user_turn_id: nil,
        assistant_turn_id: nil
      }

      # Run migration twice
      {:ok, result1} = ChatSession.code_change("1.1.0", state, nil)
      {:ok, result2} = ChatSession.code_change("1.1.0", result1, nil)

      # Should produce same structure (new timestamps will differ)
      assert Map.has_key?(result2, :message_count)
      assert Map.has_key?(result2, :total_tokens_used)
      assert result2.conversation_id == result1.conversation_id
    end
  end
end
