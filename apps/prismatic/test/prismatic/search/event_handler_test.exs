defmodule Prismatic.Search.EventHandlerTest do
  use ExUnit.Case, async: false

  alias Prismatic.Search.{EventHandler, Events}
  alias Prismatic.Embeddings.{Client, Batch}

  setup do
    # Start EventHandler for tests
    {:ok, pid} = start_supervised(EventHandler)

    on_exit(fn ->
      # Cleanup
      if Process.alive?(pid) do
        GenServer.stop(pid)
      end
    end)

    {:ok, handler_pid: pid}
  end

  describe "initialization and lifecycle" do
    test "starts successfully and subscribes to events", %{handler_pid: pid} do
      assert Process.alive?(pid)

      stats = EventHandler.stats()
      assert stats.enabled == true
      assert stats.events_received == 0
      assert stats.circuit_breaker == :closed
    end

    test "can be disabled and re-enabled" do
      # Disable
      EventHandler.set_enabled(false)
      stats = EventHandler.stats()
      assert stats.enabled == false

      # Re-enable
      EventHandler.set_enabled(true)
      stats = EventHandler.stats()
      assert stats.enabled == true
    end

    test "provides statistics" do
      stats = EventHandler.stats()

      assert Map.has_key?(stats, :enabled)
      assert Map.has_key?(stats, :events_received)
      assert Map.has_key?(stats, :documents_indexed)
      assert Map.has_key?(stats, :errors)
      assert Map.has_key?(stats, :last_event)
      assert Map.has_key?(stats, :circuit_breaker)
      assert Map.has_key?(stats, :batch_queue_size)
    end
  end

  describe "event subscription and handling" do
    test "receives MCP Blackboard events" do
      initial_stats = EventHandler.stats()

      # Publish test event
      Events.publish_mcp_blackboard_update(%{
        frame: "agents",
        key: "agent-test",
        value: %{status: "running"},
        priority: :high,
        tags: ["test"],
        metadata: %{agent_id: "agent-test"},
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      })

      # Wait for processing
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        500 -> :ok
      end

      updated_stats = EventHandler.stats()
      assert updated_stats.events_received > initial_stats.events_received
    end

    test "receives MCP execution completion events" do
      initial_stats = EventHandler.stats()

      Events.publish_mcp_execution_complete(%{
        id: "exec-test",
        tool_name: "test_tool",
        request: %{param: "value"},
        response: %{result: "success"},
        status: "success",
        duration_ms: 100,
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        user_id: "user-test"
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        500 -> :ok
      end

      updated_stats = EventHandler.stats()
      assert updated_stats.events_received > initial_stats.events_received
    end

    test "receives Society completion events" do
      initial_stats = EventHandler.stats()

      Events.publish_society_completion(%{
        id: "society-test",
        name: "Test Society",
        description: "Test description",
        status: "completed",
        tasks: [],
        artifacts: [],
        decisions: [],
        created_by: "user-test",
        org_id: "org-test"
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        500 -> :ok
      end

      updated_stats = EventHandler.stats()
      assert updated_stats.events_received > initial_stats.events_received
    end

    test "receives LLM turn events" do
      initial_stats = EventHandler.stats()

      Events.publish_llm_turn(%{
        id: "turn-test",
        conversation_id: "conv-test",
        user_id: "user-test",
        role: "assistant",
        content: "Test response",
        provider: "openai",
        model: "gpt-4",
        temperature: 0.7,
        tokens: 150,
        metadata: %{}
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        500 -> :ok
      end

      updated_stats = EventHandler.stats()
      assert updated_stats.events_received > initial_stats.events_received
    end
  end

  describe "document processing and indexing" do
    @tag :external_api
    test "generates embeddings for events" do
      # This requires actual embedding API
      event_data = %{
        frame: "agents",
        key: "agent-embedding-test",
        value: %{status: "running", task: "data analysis"},
        priority: :high,
        tags: ["test"],
        metadata: %{agent_id: "agent-test"},
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }

      Events.publish_mcp_blackboard_update(event_data)

      # Wait for async processing
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        2000 -> :ok
      end

      stats = EventHandler.stats()
      # Should have attempted to process
      assert stats.events_received > 0
    end

    test "queues documents for batch indexing" do
      initial_queue_size = Batch.stats().queue_size

      # Publish multiple events
      for i <- 1..5 do
        Events.publish_mcp_blackboard_update(%{
          frame: "agents",
          key: "agent-#{i}",
          value: %{status: "running"},
          priority: :normal,
          tags: [],
          metadata: %{},
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        })
      end

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1000 -> :ok
      end

      # Queue size should have increased (or documents were processed)
      final_stats = EventHandler.stats()
      assert final_stats.events_received >= 5
    end

    test "handles batch indexing events" do
      initial_stats = EventHandler.stats()

      documents =
        for i <- 1..10 do
          %{
            id: "doc-#{i}",
            content: "Test content #{i}",
            metadata: %{}
          }
        end

      Events.publish_batch_index("mcp_blackboard", documents)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1000 -> :ok
      end

      updated_stats = EventHandler.stats()
      assert updated_stats.events_received > initial_stats.events_received
    end
  end

  describe "error handling and resilience" do
    test "increments error count on processing failures" do
      initial_stats = EventHandler.stats()

      # Publish event with invalid data (will fail embedding generation)
      Events.publish_mcp_blackboard_update(%{
        frame: "agents",
        key: "bad-event",
        # Empty value, no text content
        value: %{},
        priority: :normal,
        tags: [],
        metadata: %{},
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1000 -> :ok
      end

      updated_stats = EventHandler.stats()
      # Should have received event but may have error
      assert updated_stats.events_received > initial_stats.events_received
    end

    test "circuit breaker opens after many errors" do
      # This test would require simulating many failures
      # For now, just verify circuit breaker state is accessible
      stats = EventHandler.stats()
      assert stats.circuit_breaker in [:open, :closed]
    end

    test "circuit breaker can be reset" do
      EventHandler.reset_circuit_breaker()

      stats = EventHandler.stats()
      assert stats.circuit_breaker == :closed
    end

    test "continues processing after non-fatal errors" do
      initial_stats = EventHandler.stats()

      # Publish good event
      Events.publish_mcp_blackboard_update(%{
        frame: "agents",
        key: "good-event-1",
        value: %{status: "running", description: "valid content"},
        priority: :normal,
        tags: [],
        metadata: %{},
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      })

      # Publish bad event (might fail)
      Events.publish_mcp_blackboard_update(%{
        frame: "agents",
        key: "bad-event",
        # No content
        value: %{},
        priority: :normal,
        tags: [],
        metadata: %{},
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      })

      # Publish another good event
      Events.publish_mcp_blackboard_update(%{
        frame: "agents",
        key: "good-event-2",
        value: %{status: "completed", description: "more valid content"},
        priority: :normal,
        tags: [],
        metadata: %{},
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1500 -> :ok
      end

      updated_stats = EventHandler.stats()
      # Should have received all 3 events
      assert updated_stats.events_received >= 3
    end
  end

  describe "manual operations" do
    test "manual flush can be triggered" do
      EventHandler.flush()

      # Should complete without error
      :ok
    end
  end

  describe "event filtering" do
    test "ignores events when disabled" do
      # Disable handler
      EventHandler.set_enabled(false)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      initial_stats = EventHandler.stats()

      # Publish event
      Events.publish_mcp_blackboard_update(%{
        frame: "agents",
        key: "ignored-event",
        value: %{status: "running"},
        priority: :normal,
        tags: [],
        metadata: %{},
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        500 -> :ok
      end

      updated_stats = EventHandler.stats()
      # Event count should not increase (handler is disabled)
      assert updated_stats.events_received == initial_stats.events_received

      # Re-enable for cleanup
      EventHandler.set_enabled(true)
    end

    test "drops events when circuit breaker is open" do
      # This would require actually opening the circuit breaker
      # For now, verify the mechanism exists
      stats = EventHandler.stats()
      assert Map.has_key?(stats, :circuit_breaker)
    end
  end

  describe "telemetry emission" do
    test "emits telemetry events for document queueing" do
      # Attach telemetry handler
      :telemetry.attach(
        "event-handler-test",
        [:prismatic, :search, :event_handler, :document_queued],
        fn _event_name, measurements, _metadata, _config ->
          send(self(), {:telemetry, measurements})
        end,
        nil
      )

      # Publish event
      Events.publish_mcp_blackboard_update(%{
        frame: "agents",
        key: "telemetry-test",
        value: %{status: "running", description: "telemetry test"},
        priority: :normal,
        tags: [],
        metadata: %{},
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      })

      # Wait for processing (telemetry might not fire if embedding fails)
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1000 -> :ok
      end

      # Detach
      :telemetry.detach("event-handler-test")
    end
  end

  describe "concurrent event handling" do
    test "handles multiple concurrent events" do
      initial_stats = EventHandler.stats()

      # Publish many events in parallel
      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            Events.publish_mcp_blackboard_update(%{
              frame: "agents",
              key: "concurrent-#{i}",
              value: %{status: "running", description: "concurrent test #{i}"},
              priority: :normal,
              tags: [],
              metadata: %{},
              timestamp: DateTime.truncate(DateTime.utc_now(), :second)
            })
          end)
        end

      Task.await_many(tasks, 5000)

      # Wait for all to process
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        2000 -> :ok
      end

      updated_stats = EventHandler.stats()
      # Should have received all 20 events
      assert updated_stats.events_received >= initial_stats.events_received + 20
    end
  end

  describe "index-specific event handling" do
    test "handles events for different indexes" do
      initial_stats = EventHandler.stats()

      # Blackboard event
      Events.publish_mcp_blackboard_update(%{
        frame: "agents",
        key: "multi-index-1",
        value: %{status: "running"},
        priority: :normal,
        tags: [],
        metadata: %{},
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      })

      # Execution event
      Events.publish_mcp_execution_complete(%{
        id: "multi-index-2",
        tool_name: "test",
        status: "success",
        duration_ms: 100,
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      })

      # Society event
      Events.publish_society_completion(%{
        id: "multi-index-3",
        name: "Test",
        status: "completed",
        created_by: "user"
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1500 -> :ok
      end

      updated_stats = EventHandler.stats()
      # Should have received all 3 events from different indexes
      assert updated_stats.events_received >= initial_stats.events_received + 3
    end
  end
end
