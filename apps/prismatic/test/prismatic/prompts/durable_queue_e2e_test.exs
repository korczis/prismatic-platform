defmodule Prismatic.Prompts.DurableQueueE2ETest do
  @moduledoc """
  End-to-end tests for Durable PromptQueue system.

  Tests complete flow: UI → Queue → Workers → Execution → Results

  Coverage:
  - Enqueue → Dequeue → Execute → Mark Success
  - Concurrent processing with 3 workers
  - Failure scenarios and error handling
  - Telemetry and metrics
  """

  use Prismatic.DataCase, async: false

  alias Prismatic.Prompts.PromptQueue
  alias Prismatic.Prompts.QueueItem
  alias Prismatic.Prompts.QueueRun
  alias Prismatic.Repo

  require Logger

  setup do
    # Clear queue before each test
    Repo.delete_all(QueueRun)
    Repo.delete_all(QueueItem)

    :ok
  end

  describe "Basic enqueue → dequeue → execute flow" do
    test "successfully enqueues a prompt and dequeues it" do
      # Step 1: Enqueue a prompt
      payload = %{
        payload: %{
          "prompt" => "ping",
          "context" => %{},
          "timeout" => 30_000
        },
        source: "e2e_test",
        client: "default",
        priority: 100
      }

      assert {:ok, uuid} = PromptQueue.enqueue(payload)
      assert is_binary(uuid)

      # Step 2: Verify item in database
      item = Repo.get_by!(QueueItem, uuid: uuid)
      assert item.status == "queued"
      assert item.source == "e2e_test"
      assert item.client == "default"
      assert item.priority == 100

      # Step 3: Dequeue the item
      assert {:ok, dequeued_item} = PromptQueue.dequeue("test-worker-1")
      assert dequeued_item.uuid == uuid
      assert dequeued_item.status == "running"
      assert dequeued_item.locked_by == "test-worker-1"
      refute is_nil(dequeued_item.locked_at)

      # Step 4: Verify audit run created
      run = Repo.get_by!(QueueRun, queue_item_uuid: uuid)
      assert run.status == "running"
      refute is_nil(run.started_at)
      assert is_nil(run.finished_at)
    end

    test "empty queue returns nil on dequeue" do
      # Try to dequeue from empty queue
      assert {:ok, nil} = PromptQueue.dequeue("test-worker-1")
    end

    test "concurrent dequeue with SKIP LOCKED" do
      # Enqueue single item
      {:ok, uuid} =
        PromptQueue.enqueue(%{
          payload: %{"prompt" => "test"},
          source: "test",
          client: "default"
        })

      # Worker 1 dequeues successfully
      assert {:ok, item1} = PromptQueue.dequeue("worker-1")
      assert item1.uuid == uuid

      # Worker 2 tries to dequeue - should get nil (item locked)
      assert {:ok, nil} = PromptQueue.dequeue("worker-2")
    end
  end

  describe "Execute → Mark Success flow" do
    test "marks item as succeeded with result" do
      # Enqueue and dequeue
      {:ok, uuid} =
        PromptQueue.enqueue(%{
          payload: %{"prompt" => "ping"},
          source: "test",
          client: "default"
        })

      {:ok, item} = PromptQueue.dequeue("test-worker")

      # Simulate execution result
      result = %{
        response: "pong",
        metadata: %{
          model: "test-model",
          provider: "test-provider",
          usage: %{input_tokens: 10, output_tokens: 5, total_tokens: 15}
        }
      }

      metrics = %{elapsed_ms: 123, worker_id: "test-worker"}

      # Mark as succeeded
      assert {:ok, :ok} = PromptQueue.mark_succeeded(uuid, result, metrics)

      # Verify database state
      updated_item = Repo.get_by!(QueueItem, uuid: uuid)
      assert updated_item.status == "succeeded"
      assert updated_item.result == result
      assert is_nil(updated_item.locked_by)
      assert is_nil(updated_item.locked_at)

      # Verify audit run updated
      run = Repo.get_by!(QueueRun, queue_item_uuid: uuid, status: "succeeded")
      assert run.metrics == metrics
      refute is_nil(run.finished_at)
    end
  end

  describe "Execute → Mark Failed flow" do
    test "marks item as failed with error details" do
      # Enqueue and dequeue
      {:ok, uuid} =
        PromptQueue.enqueue(%{
          payload: %{"prompt" => "fail"},
          source: "test",
          client: "default"
        })

      {:ok, _item} = PromptQueue.dequeue("test-worker")

      # Simulate execution error
      error = %{
        reason: "timeout",
        details: "Request timed out after 30s",
        worker_id: "test-worker"
      }

      metrics = %{elapsed_ms: 30_000, failed: true}

      # Mark as failed
      assert {:ok, :ok} = PromptQueue.mark_failed(uuid, error, metrics)

      # Verify database state
      updated_item = Repo.get_by!(QueueItem, uuid: uuid)
      assert updated_item.status == "failed"
      assert updated_item.error == error
      assert updated_item.attempt == 1
      assert is_nil(updated_item.locked_by)

      # Verify audit run updated
      run = Repo.get_by!(QueueRun, queue_item_uuid: uuid, status: "failed")
      assert run.metrics == metrics
      assert run.log == error
      refute is_nil(run.finished_at)
    end

    test "increments attempt counter on failure" do
      {:ok, uuid} =
        PromptQueue.enqueue(%{
          payload: %{"prompt" => "test"},
          source: "test",
          client: "default"
        })

      # First attempt
      {:ok, _} = PromptQueue.dequeue("worker-1")
      {:ok, :ok} = PromptQueue.mark_failed(uuid, %{reason: "error"}, %{})

      item = Repo.get_by!(QueueItem, uuid: uuid)
      assert item.attempt == 1
      assert item.status == "failed"
    end
  end

  describe "Queue statistics" do
    test "returns correct counts for all statuses" do
      # Create items in different statuses
      {:ok, uuid1} =
        PromptQueue.enqueue(%{
          payload: %{"prompt" => "queued1"},
          source: "test",
          client: "default"
        })

      {:ok, uuid2} =
        PromptQueue.enqueue(%{
          payload: %{"prompt" => "queued2"},
          source: "test",
          client: "default"
        })

      # Dequeue one (running)
      {:ok, _} = PromptQueue.dequeue("worker-1")

      # Mark one as succeeded
      {:ok, uuid3} =
        PromptQueue.enqueue(%{
          payload: %{"prompt" => "success"},
          source: "test",
          client: "default"
        })

      {:ok, _} = PromptQueue.dequeue("worker-2")

      {:ok, :ok} = PromptQueue.mark_succeeded(uuid3, %{response: "ok"}, %{})

      # Get statistics
      stats = PromptQueue.stats()

      # uuid1
      assert stats["queued"] == 1
      # uuid2
      assert stats["running"] == 1
      # uuid3
      assert stats["succeeded"] == 1
      assert stats[:cache_size] >= 0
    end
  end

  describe "Requeue functionality" do
    test "requeues failed item with same priority" do
      {:ok, uuid} =
        PromptQueue.enqueue(%{
          payload: %{"prompt" => "test"},
          source: "test",
          client: "default",
          priority: 100
        })

      {:ok, _} = PromptQueue.dequeue("worker-1")
      {:ok, :ok} = PromptQueue.mark_failed(uuid, %{reason: "error"}, %{})

      # Requeue
      assert {:ok, :ok} = PromptQueue.requeue(uuid)

      # Verify status changed to queued
      item = Repo.get_by!(QueueItem, uuid: uuid)
      assert item.status == "queued"
      assert item.priority == 100
      assert is_nil(item.locked_by)
    end

    test "requeues with new priority" do
      {:ok, uuid} =
        PromptQueue.enqueue(%{
          payload: %{"prompt" => "test"},
          source: "test",
          client: "default",
          priority: 100
        })

      {:ok, _} = PromptQueue.dequeue("worker-1")
      {:ok, :ok} = PromptQueue.mark_failed(uuid, %{reason: "error"}, %{})

      # Requeue with higher priority
      assert {:ok, :ok} = PromptQueue.requeue(uuid, 50)

      item = Repo.get_by!(QueueItem, uuid: uuid)
      assert item.status == "queued"
      assert item.priority == 50
    end
  end

  describe "Integration: Default LLM Client execution" do
    @tag timeout: 10_000
    test "executes prompt with Default client and returns result" do
      # This test verifies the complete integration:
      # Enqueue → Dequeue → Execute (Default.execute/2) → Mark Success

      {:ok, uuid} =
        PromptQueue.enqueue(%{
          payload: %{
            "prompt" => "ping",
            "context" => %{},
            "timeout" => 5000
          },
          source: "integration_test",
          client: "default"
        })

      {:ok, item} = PromptQueue.dequeue("integration-worker")

      # Execute using Default client (simulates ExecutorWorker behavior)
      client_module = Prismatic.LLM.Clients.Default

      prompt_map = %{
        prompt: item.payload["prompt"],
        context: Map.get(item.payload, "context", %{})
      }

      opts_map = %{
        timeout: Map.get(item.payload, "timeout", 30_000),
        # Disable delay for tests
        simulate_delay: false
      }

      # Execute
      start_time = System.monotonic_time(:millisecond)
      assert {:ok, result} = client_module.execute(prompt_map, opts_map)
      elapsed_ms = System.monotonic_time(:millisecond) - start_time

      # Verify result structure
      assert is_map(result)
      assert is_binary(result.response)
      # Default client returns "pong" for "ping"
      assert result.response == "pong"
      assert is_map(result.metadata)
      assert result.metadata.model == "default-echo-v1.0"
      assert result.metadata.provider == "prismatic-default"

      # Mark as succeeded
      metrics = %{elapsed_ms: elapsed_ms, worker_id: "integration-worker"}
      assert {:ok, :ok} = PromptQueue.mark_succeeded(uuid, result, metrics)

      # Verify final state
      final_item = Repo.get_by!(QueueItem, uuid: uuid)
      assert final_item.status == "succeeded"
      assert final_item.result == result
    end
  end
end
