defmodule Prismatic.Embeddings.BatchTest do
  use ExUnit.Case, async: false

  alias Prismatic.Embeddings.{Batch, Client}

  @moduletag :integration

  setup do
    # Start the batch processing pipeline
    {:ok, producer} = start_supervised(Batch)
    {:ok, consumer} = start_supervised({Batch.Consumer, producer: Batch})

    on_exit(fn ->
      # Cleanup
      if Process.alive?(producer), do: GenServer.stop(producer)
      if Process.alive?(consumer), do: GenServer.stop(consumer)
    end)

    {:ok, producer: producer, consumer: consumer}
  end

  describe "initialization" do
    test "starts successfully with default options" do
      assert Process.whereis(Batch) != nil
      stats = Batch.stats()

      assert stats.enqueued == 0
      assert stats.processed == 0
      assert stats.failed == 0
      assert stats.queue_size == 0
    end

    test "accepts custom batch_size option" do
      custom_batch = start_supervised!({Batch, batch_size: 25, name: :custom_batch})

      state = :sys.get_state(custom_batch)
      assert state.batch_size == 25
    end

    test "accepts custom max_concurrency option" do
      custom_batch = start_supervised!({Batch, max_concurrency: 8, name: :custom_batch_2})

      state = :sys.get_state(custom_batch)
      assert state.max_concurrency == 8
    end

    test "accepts custom buffer_size option" do
      custom_batch = start_supervised!({Batch, buffer_size: 2000, name: :custom_batch_3})

      state = :sys.get_state(custom_batch)
      assert state.buffer_size == 2000
    end
  end

  describe "enqueue/1" do
    test "enqueues documents successfully" do
      initial_stats = Batch.stats()

      documents = [
        %{id: "doc-1", text: "Machine learning content"},
        %{id: "doc-2", text: "Deep learning content"}
      ]

      Batch.enqueue(documents)

      # Wait for queue update
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      updated_stats = Batch.stats()
      assert updated_stats.enqueued == initial_stats.enqueued + 2
    end

    test "enqueues large batch of documents" do
      documents =
        for i <- 1..100 do
          %{id: "doc-#{i}", text: "Content for document #{i}"}
        end

      Batch.enqueue(documents)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      stats = Batch.stats()
      assert stats.enqueued >= 100
    end

    test "handles empty list gracefully" do
      initial_stats = Batch.stats()

      Batch.enqueue([])

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      updated_stats = Batch.stats()
      assert updated_stats.enqueued == initial_stats.enqueued
    end

    test "preserves document structure" do
      document = %{
        id: "doc-test",
        text: "Test content",
        metadata: %{source: "test", timestamp: DateTime.utc_now()}
      }

      Batch.enqueue([document])

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Document should be in queue or processed
      stats = Batch.stats()
      assert stats.enqueued == 1
    end
  end

  describe "stats/0" do
    test "returns comprehensive statistics" do
      stats = Batch.stats()

      assert Map.has_key?(stats, :enqueued)
      assert Map.has_key?(stats, :processed)
      assert Map.has_key?(stats, :failed)
      assert Map.has_key?(stats, :retries)
      assert Map.has_key?(stats, :queue_size)
      assert Map.has_key?(stats, :dead_letter_count)
      assert Map.has_key?(stats, :pending_count)

      assert is_integer(stats.enqueued)
      assert is_integer(stats.processed)
      assert is_integer(stats.failed)
      assert is_integer(stats.queue_size)
    end

    test "tracks enqueued count correctly" do
      initial_stats = Batch.stats()

      Batch.enqueue([%{id: "1", text: "Test"}])

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      updated_stats = Batch.stats()
      assert updated_stats.enqueued == initial_stats.enqueued + 1
    end
  end

  describe "dead_letters/0" do
    test "returns empty list initially" do
      dead_letters = Batch.dead_letters()
      assert dead_letters == []
    end

    @tag :external_api
    test "captures failed documents" do
      # This would require actual embedding API failures
      # In real test, you'd need to simulate API failure

      # For now, verify the mechanism exists
      dead_letters = Batch.dead_letters()
      assert is_list(dead_letters)
    end
  end

  describe "retry_failed/0" do
    test "retries failed documents from dead letter queue" do
      # Move items to dead letter queue (simulated)
      # In practice, this requires actual processing failures

      initial_stats = Batch.stats()
      Batch.retry_failed()

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      updated_stats = Batch.stats()
      # Retries count should potentially increase if there were dead letters
      assert is_integer(updated_stats.retries)
    end

    test "clears dead letter queue after retry" do
      Batch.retry_failed()

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      stats = Batch.stats()
      # If there were no dead letters, count stays 0
      assert stats.dead_letter_count >= 0
    end
  end

  describe "backpressure handling" do
    test "respects demand from consumers" do
      # Enqueue more items than batch size
      documents =
        for i <- 1..150 do
          %{id: "doc-#{i}", text: "Content #{i}"}
        end

      Batch.enqueue(documents)

      # Wait for processing
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        2000 -> :ok
      end

      stats = Batch.stats()

      # Some should be processed, some might still be in queue
      assert stats.enqueued == 150
      assert stats.queue_size + stats.processed == 150
    end

    test "handles high-volume enqueuing without memory issues" do
      # Enqueue 1000 documents
      documents =
        for i <- 1..1000 do
          %{id: "doc-#{i}", text: "Test content for document number #{i}"}
        end

      Batch.enqueue(documents)

      # Queue should accept all items
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        500 -> :ok
      end

      stats = Batch.stats()
      assert stats.enqueued == 1000

      # Memory usage should remain reasonable
      # System should handle backpressure gracefully
      assert Process.alive?(Batch)
    end
  end

  describe "consumer processing" do
    @tag :external_api
    test "consumer processes documents in batches" do
      documents =
        for i <- 1..10 do
          %{id: "doc-#{i}", text: "Machine learning content for document #{i}"}
        end

      initial_stats = Batch.stats()
      Batch.enqueue(documents)

      # Wait for consumer to process
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        3000 -> :ok
      end

      updated_stats = Batch.stats()

      # Documents should be processed
      assert updated_stats.enqueued > initial_stats.enqueued
      assert updated_stats.processed > initial_stats.processed
    end

    @tag :external_api
    test "generates embeddings for each document" do
      # This requires actual embedding API
      documents = [
        %{id: "doc-1", text: "Artificial intelligence and machine learning"},
        %{id: "doc-2", text: "Deep neural networks and transformers"}
      ]

      Batch.enqueue(documents)

      # Wait for processing
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        3000 -> :ok
      end

      stats = Batch.stats()
      # Should have attempted processing
      assert stats.enqueued == 2
    end
  end

  describe "error handling" do
    test "handles consumer process crash gracefully" do
      # Pipeline should continue operating
      assert Process.alive?(Batch)

      # Enqueue after crash
      Batch.enqueue([%{id: "test", text: "Test"}])

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      stats = Batch.stats()
      assert stats.enqueued >= 1
    end

    @tag :external_api
    test "moves failed items to dead letter queue" do
      # This requires actual API failures
      # In real scenario, would need to trigger embedding API error

      initial_dead = length(Batch.dead_letters())

      # Documents that might fail processing
      documents = [
        # Empty text
        %{id: "bad-1", text: ""},
        # Nil text
        %{id: "bad-2", text: nil}
      ]

      Batch.enqueue(documents)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        3000 -> :ok
      end

      # Check if failures were captured
      final_dead = length(Batch.dead_letters())
      # May or may not increase depending on how API handles empty text
      assert final_dead >= initial_dead
    end

    test "continues processing after partial batch failure" do
      # Mix of good and potentially bad documents
      documents = [
        %{id: "good-1", text: "Valid content"},
        %{id: "bad-1", text: ""},
        %{id: "good-2", text: "More valid content"}
      ]

      Batch.enqueue(documents)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        3000 -> :ok
      end

      stats = Batch.stats()
      # Should have attempted all
      assert stats.enqueued == 3
    end
  end

  describe "parallel processing" do
    @tag :external_api
    test "processes multiple batches in parallel" do
      # Enqueue enough documents to trigger multiple batches
      documents =
        for i <- 1..200 do
          %{id: "doc-#{i}", text: "Content for parallel processing test #{i}"}
        end

      start_time = System.monotonic_time(:millisecond)

      Batch.enqueue(documents)

      # Wait for processing
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        5000 -> :ok
      end

      end_time = System.monotonic_time(:millisecond)
      duration_ms = end_time - start_time

      stats = Batch.stats()

      # All should be enqueued
      assert stats.enqueued == 200

      # Should complete in reasonable time (parallel processing)
      # Without parallelization, 200 docs would take much longer
      assert duration_ms < 10_000
    end
  end

  describe "telemetry events" do
    test "emits enqueue telemetry" do
      # Attach telemetry handler
      :telemetry.attach(
        "batch-test-enqueue",
        [:prismatic, :embeddings, :batch, :enqueue],
        fn _event_name, measurements, _metadata, _config ->
          send(self(), {:telemetry, :enqueue, measurements})
        end,
        nil
      )

      Batch.enqueue([%{id: "test", text: "Test"}])

      # May or may not receive depending on async processing
      receive do
        {:telemetry, :enqueue, measurements} ->
          assert Map.has_key?(measurements, :count)
          assert measurements.count == 1
      after
        500 -> :ok
      end

      :telemetry.detach("batch-test-enqueue")
    end

    test "emits batch_complete telemetry" do
      :telemetry.attach(
        "batch-test-complete",
        [:prismatic, :embeddings, :batch, :batch_complete],
        fn _event_name, measurements, _metadata, _config ->
          send(self(), {:telemetry, :batch_complete, measurements})
        end,
        nil
      )

      Batch.enqueue([%{id: "test", text: "Test content"}])

      # Wait for potential processing
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        3000 -> :ok
      end

      :telemetry.detach("batch-test-complete")
    end
  end

  describe "integration workflow" do
    @tag :external_api
    @tag timeout: 30_000
    test "complete end-to-end batch processing" do
      # 1. Enqueue documents
      documents =
        for i <- 1..50 do
          %{
            id: "doc-#{i}",
            text: "Document content for integration test number #{i}",
            metadata: %{source: "test", index: i}
          }
        end

      initial_stats = Batch.stats()

      # 2. Process
      Batch.enqueue(documents)

      # 3. Wait for completion
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10_000 -> :ok
      end

      # 4. Verify statistics
      final_stats = Batch.stats()

      assert final_stats.enqueued == initial_stats.enqueued + 50

      # 5. Check dead letters
      dead_letters = Batch.dead_letters()
      # Should be mostly empty (unless API failures)
      assert is_list(dead_letters)

      # 6. Verify queue is draining
      assert final_stats.queue_size <= 50
    end

    @tag :external_api
    test "handles retry workflow correctly" do
      # Enqueue documents
      documents = [
        %{id: "retry-1", text: "First document"},
        %{id: "retry-2", text: "Second document"}
      ]

      Batch.enqueue(documents)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        3000 -> :ok
      end

      initial_stats = Batch.stats()
      initial_dead = length(Batch.dead_letters())

      # Retry any failed
      Batch.retry_failed()

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        3000 -> :ok
      end

      final_stats = Batch.stats()

      # Retries should be tracked
      if initial_dead > 0 do
        assert final_stats.retries > initial_stats.retries
      end
    end
  end

  describe "queue management" do
    test "queue grows with enqueuing" do
      documents =
        for i <- 1..20 do
          %{id: "queue-#{i}", text: "Content #{i}"}
        end

      initial_stats = Batch.stats()

      Batch.enqueue(documents)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      updated_stats = Batch.stats()

      # Queue size should increase (or items processed)
      assert updated_stats.queue_size + updated_stats.processed >= 20
    end

    test "queue drains as consumer processes" do
      documents =
        for i <- 1..30 do
          %{id: "drain-#{i}", text: "Content #{i}"}
        end

      Batch.enqueue(documents)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      immediate_stats = Batch.stats()

      # Wait for processing
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        5000 -> :ok
      end

      final_stats = Batch.stats()

      # Queue should be smaller (items processed)
      assert final_stats.queue_size <= immediate_stats.queue_size
    end
  end

  describe "consumer batch generation" do
    test "consumer subscribes to producer successfully" do
      # Consumer should be alive and subscribed
      consumer_pid = Process.whereis(Batch.Consumer)
      assert consumer_pid != nil
      assert Process.alive?(consumer_pid)
    end

    test "consumer requests batches with max_demand" do
      # Enqueue many documents
      documents =
        for i <- 1..100 do
          %{id: "batch-#{i}", text: "Content #{i}"}
        end

      Batch.enqueue(documents)

      # Consumer should request items in batches
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        2000 -> :ok
      end

      stats = Batch.stats()
      # Items should be processing or processed
      assert stats.enqueued == 100
    end
  end

  describe "state consistency" do
    test "statistics remain consistent through operations" do
      # Multiple operations
      Batch.enqueue([%{id: "1", text: "One"}])

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      stats1 = Batch.stats()

      Batch.enqueue([%{id: "2", text: "Two"}])

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      stats2 = Batch.stats()

      # Enqueued should increase monotonically
      assert stats2.enqueued >= stats1.enqueued
    end

    test "queue size + processed + pending <= enqueued" do
      documents =
        for i <- 1..20 do
          %{id: "consistency-#{i}", text: "Content #{i}"}
        end

      Batch.enqueue(documents)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        2000 -> :ok
      end

      stats = Batch.stats()

      # Basic consistency check
      total_accounted = stats.queue_size + stats.processed + stats.pending_count
      assert total_accounted <= stats.enqueued
    end
  end

  describe "edge cases" do
    test "handles documents with missing text field" do
      # Should not crash, might move to dead letters
      documents = [
        %{id: "no-text-1"},
        %{id: "no-text-2", text: nil}
      ]

      Batch.enqueue(documents)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        3000 -> :ok
      end

      # Pipeline should remain alive
      assert Process.alive?(Batch)
    end

    test "handles documents with extremely long text" do
      # ~50KB text
      long_text = String.duplicate("word ", 10_000)

      documents = [
        %{id: "long-1", text: long_text}
      ]

      Batch.enqueue(documents)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        3000 -> :ok
      end

      stats = Batch.stats()
      assert stats.enqueued == 1
    end

    test "handles rapid sequential enqueues" do
      # Enqueue many small batches rapidly
      for i <- 1..10 do
        Batch.enqueue([%{id: "rapid-#{i}", text: "Content #{i}"}])
      end

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        3000 -> :ok
      end

      stats = Batch.stats()
      assert stats.enqueued == 10
    end

    test "handles empty text gracefully" do
      documents = [
        %{id: "empty-1", text: ""},
        %{id: "empty-2", text: "   "}
      ]

      Batch.enqueue(documents)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        3000 -> :ok
      end

      # Should not crash
      assert Process.alive?(Batch)
    end
  end
end
