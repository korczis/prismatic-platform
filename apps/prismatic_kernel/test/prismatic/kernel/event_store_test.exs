defmodule Prismatic.Kernel.EventStoreTest do
  use ExUnit.Case, async: true
  # Doctests skipped - they require a global EventStore instance
  # Comprehensive unit tests below provide equivalent coverage
  # doctest Prismatic.Kernel.EventStore

  alias Prismatic.Kernel.EventStore

  setup do
    # Start EventStore with unique name for each test
    name = :"event_store_#{:rand.uniform(1_000_000)}"
    {:ok, pid} = EventStore.start_link(name: name, max_events: 100)

    on_exit(fn ->
      if Process.alive?(pid), do: GenServer.stop(pid)
    end)

    {:ok, store: name}
  end

  describe "append/3" do
    test "appends event and returns event ID", %{store: store} do
      assert {:ok, event_id} =
               GenServer.call(store, {:append, :health_check, %{score: 95}, %{}}, 5_000)

      assert is_binary(event_id)
      assert String.starts_with?(event_id, "evt_")
    end

    test "appends multiple events with unique IDs", %{store: store} do
      {:ok, id1} = GenServer.call(store, {:append, :health_check, %{score: 95}, %{}}, 5_000)
      {:ok, id2} = GenServer.call(store, {:append, :health_check, %{score: 90}, %{}}, 5_000)
      {:ok, id3} = GenServer.call(store, {:append, :healing_started, %{component: "storage"}, %{}}, 5_000)

      assert id1 != id2
      assert id2 != id3
    end

    test "stores event data and metadata correctly", %{store: store} do
      data = %{score: 95, component: "kernel"}
      metadata = %{priority: :high, user: "system"}

      {:ok, event_id} = GenServer.call(store, {:append, :health_check, data, metadata}, 5_000)
      {:ok, event} = GenServer.call(store, {:get_event, event_id}, 5_000)

      assert event.type == :health_check
      assert event.data == data
      assert event.metadata == metadata
      assert %DateTime{} = event.timestamp
    end
  end

  describe "get_event/1" do
    test "retrieves event by ID", %{store: store} do
      {:ok, event_id} = GenServer.call(store, {:append, :health_check, %{score: 95}, %{}}, 5_000)
      {:ok, event} = GenServer.call(store, {:get_event, event_id}, 5_000)

      assert event.id == event_id
      assert event.type == :health_check
      assert event.data.score == 95
    end

    test "returns error for non-existent event", %{store: store} do
      assert {:error, :not_found} = GenServer.call(store, {:get_event, "nonexistent"}, 5_000)
    end
  end

  describe "get_events/1" do
    test "retrieves all events", %{store: store} do
      GenServer.call(store, {:append, :health_check, %{score: 95}, %{}}, 5_000)
      GenServer.call(store, {:append, :healing_started, %{component: "storage"}, %{}}, 5_000)
      GenServer.call(store, {:append, :diagnostic_run, %{result: "ok"}, %{}}, 5_000)

      {:ok, events} = GenServer.call(store, {:get_events, :all}, 5_000)

      assert length(events) == 3
      assert Enum.map(events, & &1.type) == [:health_check, :healing_started, :diagnostic_run]
    end

    test "filters events by type", %{store: store} do
      GenServer.call(store, {:append, :health_check, %{score: 95}, %{}}, 5_000)
      GenServer.call(store, {:append, :health_check, %{score: 90}, %{}}, 5_000)
      GenServer.call(store, {:append, :healing_started, %{component: "storage"}, %{}}, 5_000)

      {:ok, events} = GenServer.call(store, {:get_events, {:type, :health_check}}, 5_000)

      assert length(events) == 2
      assert Enum.all?(events, &(&1.type == :health_check))
    end

    test "filters events by timestamp range", %{store: store} do
      now = DateTime.utc_now()
      past = DateTime.add(now, -3600, :second)
      future = DateTime.add(now, 3600, :second)

      # Add events
      GenServer.call(store, {:append, :health_check, %{score: 95}, %{}}, 5_000)
      GenServer.call(store, {:append, :healing_started, %{component: "storage"}, %{}}, 5_000)
      GenServer.call(store, {:append, :diagnostic_run, %{result: "ok"}, %{}}, 5_000)

      # Get events since past (should get all)
      {:ok, events_since} = GenServer.call(store, {:get_events, {:since, past}}, 5_000)
      assert length(events_since) == 3

      # Get events in range
      {:ok, events_range} = GenServer.call(store, {:get_events, {:range, past, future}}, 5_000)
      assert length(events_range) == 3
    end

    test "filters events with custom function", %{store: store} do
      GenServer.call(store, {:append, :health_check, %{score: 95}, %{}}, 5_000)
      GenServer.call(store, {:append, :health_check, %{score: 85}, %{}}, 5_000)
      GenServer.call(store, {:append, :health_check, %{score: 75}, %{}}, 5_000)

      filter_fn = fn event -> event.data.score > 80 end
      {:ok, events} = GenServer.call(store, {:get_events, filter_fn}, 5_000)

      assert length(events) == 2
      assert Enum.all?(events, &(&1.data.score > 80))
    end

    test "returns events in chronological order", %{store: store} do
      {:ok, id1} = GenServer.call(store, {:append, :health_check, %{num: 1}, %{}}, 5_000)
      {:ok, id2} = GenServer.call(store, {:append, :health_check, %{num: 2}, %{}}, 5_000)
      {:ok, id3} = GenServer.call(store, {:append, :health_check, %{num: 3}, %{}}, 5_000)

      {:ok, events} = GenServer.call(store, {:get_events, :all}, 5_000)
      event_ids = Enum.map(events, & &1.id)

      assert event_ids == [id1, id2, id3]
    end
  end

  describe "count_events/1" do
    test "counts all events", %{store: store} do
      GenServer.call(store, {:append, :health_check, %{score: 95}, %{}}, 5_000)
      GenServer.call(store, {:append, :healing_started, %{component: "storage"}, %{}}, 5_000)
      GenServer.call(store, {:append, :diagnostic_run, %{result: "ok"}, %{}}, 5_000)

      {:ok, count} = GenServer.call(store, {:count_events, :all}, 5_000)
      assert count == 3
    end

    test "counts events by type", %{store: store} do
      GenServer.call(store, {:append, :health_check, %{score: 95}, %{}}, 5_000)
      GenServer.call(store, {:append, :health_check, %{score: 90}, %{}}, 5_000)
      GenServer.call(store, {:append, :healing_started, %{component: "storage"}, %{}}, 5_000)

      {:ok, count} = GenServer.call(store, {:count_events, {:type, :health_check}}, 5_000)
      assert count == 2
    end

    test "counts events with custom filter", %{store: store} do
      GenServer.call(store, {:append, :health_check, %{score: 95}, %{}}, 5_000)
      GenServer.call(store, {:append, :health_check, %{score: 85}, %{}}, 5_000)
      GenServer.call(store, {:append, :health_check, %{score: 75}, %{}}, 5_000)

      filter_fn = fn event -> event.data.score > 80 end
      {:ok, count} = GenServer.call(store, {:count_events, filter_fn}, 5_000)

      assert count == 2
    end
  end

  describe "stream_events/1" do
    test "streams all events", %{store: store} do
      GenServer.call(store, {:append, :health_check, %{score: 95}, %{}}, 5_000)
      GenServer.call(store, {:append, :healing_started, %{component: "storage"}, %{}}, 5_000)
      GenServer.call(store, {:append, :diagnostic_run, %{result: "ok"}, %{}}, 5_000)

      stream = GenServer.call(store, {:stream_events, :all}, 5_000)
      events = Enum.to_list(stream)

      assert length(events) == 3
    end

    test "streams events by type", %{store: store} do
      GenServer.call(store, {:append, :health_check, %{score: 95}, %{}}, 5_000)
      GenServer.call(store, {:append, :health_check, %{score: 90}, %{}}, 5_000)
      GenServer.call(store, {:append, :healing_started, %{component: "storage"}, %{}}, 5_000)

      stream = GenServer.call(store, {:stream_events, {:type, :health_check}}, 5_000)
      events = Enum.to_list(stream)

      assert length(events) == 2
      assert Enum.all?(events, &(&1.type == :health_check))
    end

    test "supports lazy evaluation", %{store: store} do
      # Add many events
      for i <- 1..50 do
        GenServer.call(store, {:append, :health_check, %{num: i}, %{}}, 5_000)
      end

      stream = GenServer.call(store, {:stream_events, :all}, 5_000)

      # Take only first 10
      events = Enum.take(stream, 10)
      assert length(events) == 10
    end
  end

  describe "clear/0" do
    test "removes all events", %{store: store} do
      GenServer.call(store, {:append, :health_check, %{score: 95}, %{}}, 5_000)
      GenServer.call(store, {:append, :healing_started, %{component: "storage"}, %{}}, 5_000)

      {:ok, count_before} = GenServer.call(store, {:count_events, :all}, 5_000)
      assert count_before == 2

      :ok = GenServer.call(store, :clear, 5_000)

      {:ok, count_after} = GenServer.call(store, {:count_events, :all}, 5_000)
      assert count_after == 0
    end

    test "clears indexes", %{store: store} do
      {:ok, event_id} = GenServer.call(store, {:append, :health_check, %{score: 95}, %{}}, 5_000)

      :ok = GenServer.call(store, :clear, 5_000)

      assert {:error, :not_found} = GenServer.call(store, {:get_event, event_id}, 5_000)
      {:ok, events_by_type} = GenServer.call(store, {:get_events, {:type, :health_check}}, 5_000)
      assert events_by_type == []
    end
  end

  describe "max_events limit" do
    test "enforces max events limit" do
      {:ok, pid} = EventStore.start_link(max_events: 5)

      # Add 10 events
      for i <- 1..10 do
        GenServer.call(pid, {:append, :health_check, %{num: i}, %{}}, 5_000)
      end

      # Should only keep last 5
      {:ok, events} = GenServer.call(pid, {:get_events, :all}, 5_000)
      assert length(events) == 5

      # Should have events 6-10
      event_nums = Enum.map(events, & &1.data.num)
      assert event_nums == [6, 7, 8, 9, 10]

      GenServer.stop(pid)
    end
  end

  describe "concurrent access" do
    test "handles concurrent appends", %{store: store} do
      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            GenServer.call(store, {:append, :health_check, %{num: i}, %{}}, 5_000)
          end)
        end

      results = Task.await_many(tasks)

      # All should succeed
      assert Enum.all?(results, fn {:ok, _id} -> true end)

      # Should have 50 events
      {:ok, count} = GenServer.call(store, {:count_events, :all}, 5_000)
      assert count == 50
    end

    test "handles concurrent reads", %{store: store} do
      # Add some events
      for i <- 1..10 do
        GenServer.call(store, {:append, :health_check, %{num: i}, %{}}, 5_000)
      end

      # Concurrent reads
      tasks =
        for _ <- 1..20 do
          Task.async(fn ->
            GenServer.call(store, {:get_events, :all}, 5_000)
          end)
        end

      results = Task.await_many(tasks)

      # All should succeed with same result
      assert Enum.all?(results, fn {:ok, events} -> length(events) == 10 end)
    end
  end

  describe "event types" do
    test "supports all event types" do
      {:ok, pid} = EventStore.start_link()

      event_types = [
        :health_check,
        :diagnostic_run,
        :healing_started,
        :healing_completed,
        :adr_generated,
        :config_changed,
        :error_detected
      ]

      for event_type <- event_types do
        {:ok, _id} = GenServer.call(pid, {:append, event_type, %{test: true}, %{}}, 5_000)
      end

      {:ok, events} = GenServer.call(pid, {:get_events, :all}, 5_000)
      assert length(events) == length(event_types)

      GenServer.stop(pid)
    end
  end
end
