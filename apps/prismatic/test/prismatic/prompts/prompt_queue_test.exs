defmodule Prismatic.Prompts.PromptQueueTest do
  use ExUnit.Case, async: false
  doctest Prismatic.Prompts.PromptQueue

  alias Prismatic.Prompts.PromptQueue

  setup do
    # Start the queue if not already started
    case Process.whereis(PromptQueue) do
      nil ->
        {:ok, _pid} = PromptQueue.start_link([])
        :ok

      _pid ->
        # Clear the queue before each test
        GenServer.call(PromptQueue, :list)
        |> Enum.each(fn item ->
          GenServer.call(PromptQueue, {:complete, item.run_id})
        end)

        :ok
    end

    :ok
  end

  describe "enqueue/2" do
    test "enqueues a run with default priority" do
      run_id = "test-run-#{System.unique_integer()}"
      assert :ok = PromptQueue.enqueue(run_id)

      stats = PromptQueue.stats()
      assert stats.queue_size >= 1
    end

    test "enqueues a run with custom priority" do
      run_id = "test-run-#{System.unique_integer()}"
      assert :ok = PromptQueue.enqueue(run_id, priority: :high)

      stats = PromptQueue.stats()
      assert stats.queue_size >= 1
    end

    test "enqueues a run with metadata" do
      run_id = "test-run-#{System.unique_integer()}"
      metadata = %{user_id: "user-123", source: "test"}

      assert :ok = PromptQueue.enqueue(run_id, metadata: metadata)

      stats = PromptQueue.stats()
      assert stats.queue_size >= 1
    end
  end

  describe "take/0" do
    test "returns empty when queue is empty" do
      # Drain the queue first
      drain_queue()

      assert :empty = PromptQueue.take()
    end

    test "returns the next run_id when queue has items" do
      run_id = "test-run-#{System.unique_integer()}"
      :ok = PromptQueue.enqueue(run_id)

      assert {:ok, ^run_id} = PromptQueue.take()
    end

    test "FIFO ordering - first in, first out" do
      run_id_1 = "test-run-1-#{System.unique_integer()}"
      run_id_2 = "test-run-2-#{System.unique_integer()}"

      :ok = PromptQueue.enqueue(run_id_1)
      :ok = PromptQueue.enqueue(run_id_2)

      assert {:ok, ^run_id_1} = PromptQueue.take()
      assert {:ok, ^run_id_2} = PromptQueue.take()
      assert :empty = PromptQueue.take()
    end
  end

  describe "complete/1" do
    test "marks a run as completed and removes from queue" do
      run_id = "test-run-#{System.unique_integer()}"
      :ok = PromptQueue.enqueue(run_id)

      assert :ok = PromptQueue.complete(run_id)

      # Taking should now return empty (since we didn't take it first)
      # But the complete call should have cleaned it up
      list = PromptQueue.list()
      refute Enum.any?(list, &(&1.run_id == run_id))
    end
  end

  describe "fail/2" do
    test "retries a failed run up to max retries" do
      run_id = "test-run-#{System.unique_integer()}"
      :ok = PromptQueue.enqueue(run_id)

      # Take the run
      {:ok, ^run_id} = PromptQueue.take()

      # Fail it (should retry)
      assert {:retry, 1} = PromptQueue.fail(run_id, "test error")

      # Should be back in queue
      assert {:ok, ^run_id} = PromptQueue.take()

      # Fail again
      assert {:retry, 2} = PromptQueue.fail(run_id, "test error 2")

      # Should be back in queue
      assert {:ok, ^run_id} = PromptQueue.take()

      # Fail again
      assert {:retry, 3} = PromptQueue.fail(run_id, "test error 3")

      # Should be back in queue
      assert {:ok, ^run_id} = PromptQueue.take()

      # Fail one more time - should reach max retries
      assert :ok = PromptQueue.fail(run_id, "test error 4")

      # Should NOT be in queue anymore
      list = PromptQueue.list()
      refute Enum.any?(list, &(&1.run_id == run_id))
    end
  end

  describe "stats/0" do
    test "returns correct queue statistics" do
      stats = PromptQueue.stats()

      assert is_integer(stats.queue_size)
      assert is_integer(stats.processed_count)
      assert is_integer(stats.error_count)
      assert is_atom(stats.node_name)
      assert is_map(stats.table_info)
    end

    test "queue_size increments when items are added" do
      initial_stats = PromptQueue.stats()
      initial_size = initial_stats.queue_size

      run_id = "test-run-#{System.unique_integer()}"
      :ok = PromptQueue.enqueue(run_id)

      new_stats = PromptQueue.stats()
      assert new_stats.queue_size == initial_size + 1
    end
  end

  describe "list/0" do
    test "returns list of all queued items" do
      drain_queue()

      run_id_1 = "test-run-1-#{System.unique_integer()}"
      run_id_2 = "test-run-2-#{System.unique_integer()}"

      :ok = PromptQueue.enqueue(run_id_1)
      :ok = PromptQueue.enqueue(run_id_2)

      list = PromptQueue.list()

      assert length(list) >= 2
      assert Enum.any?(list, &(&1.run_id == run_id_1))
      assert Enum.any?(list, &(&1.run_id == run_id_2))
    end

    test "returns items in FIFO order" do
      drain_queue()

      run_id_1 = "test-run-1-#{System.unique_integer()}"
      run_id_2 = "test-run-2-#{System.unique_integer()}"

      :ok = PromptQueue.enqueue(run_id_1)
      # Small delay to ensure different timestamps
      Process.sleep(1)
      :ok = PromptQueue.enqueue(run_id_2)

      list = PromptQueue.list()
      run_ids = Enum.map(list, & &1.run_id)

      idx_1 = Enum.find_index(run_ids, &(&1 == run_id_1))
      idx_2 = Enum.find_index(run_ids, &(&1 == run_id_2))

      assert idx_1 < idx_2, "Expected FIFO ordering"
    end
  end

  # Helper function to drain the queue
  defp drain_queue do
    case PromptQueue.take() do
      :empty -> :ok
      {:ok, _} -> drain_queue()
    end
  end
end
