defmodule PrismaticHydraNexus.Resolution.Pipeline.ProducerTest do
  use ExUnit.Case

  alias PrismaticHydraNexus.Resolution.Pipeline.Producer

  # The Producer is started as part of the Broadway pipeline,
  # but we can test it standalone for queue operations.

  describe "standalone producer" do
    setup do
      {:ok, pid} = Producer.start_link([])
      on_exit(fn -> if Process.alive?(pid), do: GenStage.stop(pid) end)
      %{pid: pid}
    end

    test "starts with empty queue" do
      assert Producer.queue_depth() == 0
    end

    test "enqueues events" do
      event = %{adapter_key: "test", data: %{name: "Test"}}
      assert :ok = Producer.enqueue(event)
      assert Producer.queue_depth() >= 0
    end

    test "enqueues batch of events" do
      events = for i <- 1..5, do: %{adapter_key: "test_#{i}", data: %{name: "Test #{i}"}}
      assert {:ok, count} = Producer.enqueue_batch(events)
      assert count == 5
    end

    test "returns metrics" do
      metrics = Producer.metrics()
      assert Map.has_key?(metrics, :queue_depth)
      assert Map.has_key?(metrics, :total_enqueued)
      assert Map.has_key?(metrics, :total_dispatched)
      assert Map.has_key?(metrics, :dropped)
      assert Map.has_key?(metrics, :pending_demand)
    end

    test "tracks enqueue count" do
      for i <- 1..3 do
        Producer.enqueue(%{id: i, data: %{name: "test_#{i}"}})
      end

      metrics = Producer.metrics()
      assert metrics.total_enqueued == 3
    end
  end
end
