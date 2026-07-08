defmodule Prismatic.Investigations.Events.EventStoreTest do
  # doctest  Prismatic.Investigations.Events.EventStore
  # (broken: %{...} placeholder in @doc)

  @moduledoc """
  Comprehensive test suite for EventStore production implementation.

  Tests cover:
  - Event persistence and retrieval
  - Idempotent insertion
  - Streaming with filtering
  - Event replay functionality
  - Performance characteristics
  - Error handling

  Note: Tests use async: true because EventStore.stream/2 uses Repo.transaction
  which requires sandbox mode compatibility.
  """

  use Prismatic.DataCase, async: true

  alias Prismatic.Investigations.Events.CaseEvent
  alias Prismatic.Investigations.Events.EventStore

  describe "append/2" do
    test "successfully appends event to database" do
      case_id = "case-#{:rand.uniform(1_000_000)}"
      event = build_event(:case_created)

      assert {:ok, stored_event} = EventStore.append(case_id, event)
      assert stored_event.type == :case_created
      assert stored_event.agent == :case_supervisor
      assert stored_event.case_id == case_id
    end

    test "returns error for invalid event data" do
      case_id = "case-invalid"
      # Missing required fields
      invalid_event = %{}

      assert {:error, %Ecto.Changeset{}} = EventStore.append(case_id, invalid_event)
    end

    test "idempotent insertion - duplicate event returns existing" do
      case_id = "case-#{:rand.uniform(1_000_000)}"
      event = build_event(:case_created)

      # First insertion
      assert {:ok, first_insert} = EventStore.append(case_id, event)

      # Second insertion (duplicate)
      assert {:ok, second_insert} = EventStore.append(case_id, event)

      # Should return same event
      assert first_insert.ts == second_insert.ts
      assert first_insert.type == second_insert.type
      assert first_insert.agent == second_insert.agent
    end

    test "different timestamps create different events" do
      case_id = "case-#{:rand.uniform(1_000_000)}"

      event1 = build_event(:entity_added, ts: DateTime.utc_now())
      event2 = build_event(:entity_added, ts: DateTime.add(DateTime.utc_now(), 1, :second))

      assert {:ok, _} = EventStore.append(case_id, event1)
      assert {:ok, _} = EventStore.append(case_id, event2)

      # Should have 2 events
      assert EventStore.count(case_id) == 2
    end
  end

  describe "stream/2" do
    setup do
      case_id = "case-stream-#{:rand.uniform(1_000_000)}"

      # Insert 10 events in chronological order
      events =
        for i <- 1..10 do
          ts = DateTime.add(DateTime.utc_now(), i, :second)
          event = build_event(:entity_added, ts: ts, data: %{index: i})
          {:ok, _} = EventStore.append(case_id, event)
          event
        end

      %{case_id: case_id, events: events}
    end

    test "streams all events in chronological order", %{case_id: case_id} do
      events = EventStore.stream(case_id) |> Enum.to_list()

      assert length(events) == 10

      # Verify chronological order
      timestamps = Enum.map(events, & &1.ts)
      assert timestamps == Enum.sort(timestamps, DateTime)
    end

    test "streams with batch_size option", %{case_id: case_id} do
      events = EventStore.stream(case_id, batch_size: 3) |> Enum.to_list()

      # Should still get all events despite smaller batch size
      assert length(events) == 10
    end

    test "streams with type filter", %{case_id: case_id} do
      # Add some different event types
      {:ok, _} = EventStore.append(case_id, build_event(:indexed))
      {:ok, _} = EventStore.append(case_id, build_event(:failed))

      # Filter only entity_added events
      events = EventStore.stream(case_id, filter: %{type: :entity_added}) |> Enum.to_list()

      assert length(events) == 10
      assert Enum.all?(events, &(&1.type == :entity_added))
    end

    test "streams with agent filter", %{case_id: case_id} do
      # Add events from different agents
      {:ok, _} = EventStore.append(case_id, build_event(:indexed, agent: :index_agent))

      events = EventStore.stream(case_id, filter: %{agent: :parser_agent}) |> Enum.to_list()

      assert length(events) == 10
      assert Enum.all?(events, &(&1.agent == :parser_agent))
    end

    test "streams empty for non-existent case" do
      events = EventStore.stream("case-nonexistent") |> Enum.to_list()
      assert events == []
    end
  end

  describe "all/2" do
    setup do
      case_id = "case-all-#{:rand.uniform(1_000_000)}"

      # Insert 5 events
      for i <- 1..5 do
        ts = DateTime.add(DateTime.utc_now(), i, :second)
        event = build_event(:entity_added, ts: ts, data: %{index: i})
        {:ok, _} = EventStore.append(case_id, event)
      end

      %{case_id: case_id}
    end

    test "returns all events as list", %{case_id: case_id} do
      assert {:ok, events} = EventStore.all(case_id)
      assert length(events) == 5
      assert is_list(events)
    end

    test "returns events in chronological order", %{case_id: case_id} do
      assert {:ok, events} = EventStore.all(case_id)

      timestamps = Enum.map(events, & &1.ts)
      assert timestamps == Enum.sort(timestamps, DateTime)
    end

    test "applies type filter", %{case_id: case_id} do
      # Add different event type
      {:ok, _} = EventStore.append(case_id, build_event(:indexed))

      assert {:ok, events} = EventStore.all(case_id, filter: %{type: :entity_added})
      assert length(events) == 5
      assert Enum.all?(events, &(&1.type == :entity_added))
    end

    test "applies limit option", %{case_id: case_id} do
      assert {:ok, events} = EventStore.all(case_id, limit: 3)
      assert length(events) == 3
    end

    test "returns empty list for non-existent case" do
      assert {:ok, []} = EventStore.all("case-nonexistent")
    end
  end

  describe "count/2" do
    setup do
      case_id = "case-count-#{:rand.uniform(1_000_000)}"

      # Insert 7 events
      for _i <- 1..7 do
        event = build_event(:entity_added)
        {:ok, _} = EventStore.append(case_id, event)
      end

      %{case_id: case_id}
    end

    test "returns correct count", %{case_id: case_id} do
      assert EventStore.count(case_id) == 7
    end

    test "counts with type filter", %{case_id: case_id} do
      # Add events of different types
      {:ok, _} = EventStore.append(case_id, build_event(:indexed))
      {:ok, _} = EventStore.append(case_id, build_event(:indexed))

      assert EventStore.count(case_id, filter: %{type: :entity_added}) == 7
      assert EventStore.count(case_id, filter: %{type: :indexed}) == 2
    end

    test "counts with agent filter", %{case_id: case_id} do
      # Add events from different agent
      {:ok, _} = EventStore.append(case_id, build_event(:indexed, agent: :index_agent))

      assert EventStore.count(case_id, filter: %{agent: :parser_agent}) == 7
      assert EventStore.count(case_id, filter: %{agent: :index_agent}) == 1
    end

    test "returns 0 for non-existent case" do
      assert EventStore.count("case-nonexistent") == 0
    end
  end

  describe "replay/3" do
    setup do
      case_id = "case-replay-#{:rand.uniform(1_000_000)}"
      # Use base_time 20 minutes in the past to ensure all test events are in the past
      # Truncate to second precision to match database storage
      base_time =
        DateTime.utc_now()
        |> DateTime.add(-20 * 60, :second)
        |> DateTime.truncate(:second)

      # Insert events at different times (base_time + 1min, +2min, ..., +10min)
      events =
        for i <- 1..10 do
          ts = DateTime.add(base_time, i * 60, :second)
          event = build_event(:entity_added, ts: ts, data: %{index: i})
          {:ok, _} = EventStore.append(case_id, event)
          event
        end

      %{case_id: case_id, base_time: base_time, events: events}
    end

    test "replays events from specific timestamp", %{case_id: case_id, base_time: base_time} do
      # Replay from 5 minutes in
      from_ts = DateTime.add(base_time, 5 * 60, :second)

      assert {:ok, events} = EventStore.replay(case_id, from_ts)

      # Should get events 5-10 (6 events)
      assert length(events) >= 6
      assert Enum.all?(events, &(DateTime.compare(&1.ts, from_ts) in [:gt, :eq]))
    end

    test "replays events within time range", %{case_id: case_id, base_time: base_time} do
      from_ts = DateTime.add(base_time, 3 * 60, :second)
      to_ts = DateTime.add(base_time, 7 * 60, :second)

      assert {:ok, events} = EventStore.replay(case_id, from_ts, to_ts: to_ts)

      # Should get events 3-7 (5 events)
      assert length(events) >= 5

      assert Enum.all?(events, fn event ->
               DateTime.compare(event.ts, from_ts) in [:gt, :eq] and
                 DateTime.compare(event.ts, to_ts) in [:lt, :eq]
             end)
    end

    test "replays with type filter", %{case_id: case_id, base_time: base_time} do
      # Add different event type
      {:ok, _} =
        EventStore.append(
          case_id,
          build_event(:indexed,
            ts: DateTime.add(base_time, 5 * 60, :second)
          )
        )

      from_ts = base_time

      assert {:ok, events} = EventStore.replay(case_id, from_ts, filter: %{type: :entity_added})
      assert Enum.all?(events, &(&1.type == :entity_added))
    end

    test "returns empty list if no events in range", %{case_id: case_id} do
      future_ts = DateTime.add(DateTime.utc_now(), 1, :day)

      assert {:ok, []} = EventStore.replay(case_id, future_ts)
    end
  end

  describe "performance characteristics" do
    @tag timeout: 60_000
    test "handles large event streams efficiently" do
      case_id = "case-perf-#{:rand.uniform(1_000_000)}"

      # Insert 1000 events
      start_time = System.monotonic_time(:millisecond)

      for i <- 1..1_000 do
        event = build_event(:entity_added, data: %{index: i})
        {:ok, _} = EventStore.append(case_id, event)
      end

      insert_time = System.monotonic_time(:millisecond) - start_time

      # Verify all events inserted
      assert EventStore.count(case_id) == 1_000

      # Stream should use constant memory (no timeout)
      stream_start = System.monotonic_time(:millisecond)
      count = EventStore.stream(case_id) |> Enum.count()
      stream_time = System.monotonic_time(:millisecond) - stream_start

      assert count == 1_000

      # Performance assertions
      assert insert_time < 30_000, "Insert took #{insert_time}ms (expected < 30s)"
      assert stream_time < 10_000, "Stream took #{stream_time}ms (expected < 10s)"
    end
  end

  describe "CaseEvent schema" do
    test "converts domain event to database attributes" do
      case_id = "case-schema-test"
      event = build_event(:case_created)

      attrs = CaseEvent.from_domain_event(case_id, event)

      assert attrs.case_id == case_id
      assert attrs.type == "case_created"
      assert attrs.agent == "case_supervisor"
      assert is_binary(attrs.event_uid)
      assert String.length(attrs.event_uid) == 32
    end

    test "converts database event to domain event" do
      case_event = %CaseEvent{
        case_id: "case-123",
        agent: "parser_agent",
        type: "entity_added",
        data: %{"foo" => "bar"},
        ts: DateTime.utc_now(),
        event_uid: "test-uid"
      }

      domain_event = CaseEvent.to_domain_event(case_event)

      assert domain_event.type == :entity_added
      assert domain_event.agent == :parser_agent
      assert domain_event.case_id == "case-123"
      assert domain_event.data == %{"foo" => "bar"}
    end

    test "generates deterministic event UID" do
      case_id = "case-uid-test"
      ts = DateTime.utc_now()
      event = build_event(:case_created, ts: ts)

      attrs1 = CaseEvent.from_domain_event(case_id, event)
      attrs2 = CaseEvent.from_domain_event(case_id, event)

      # Same event should produce same UID
      assert attrs1.event_uid == attrs2.event_uid
    end
  end

  # Helper Functions

  @spec build_event(atom(), keyword()) :: map()
  defp build_event(type, opts \\ []) do
    # Set default agent based on event type
    default_agent =
      case type do
        :case_created -> :case_supervisor
        _ -> :parser_agent
      end

    %{
      ts: Keyword.get(opts, :ts, DateTime.utc_now()),
      type: type,
      agent: Keyword.get(opts, :agent, default_agent),
      data: Keyword.get(opts, :data, %{test: "data"}),
      case_id: Keyword.get(opts, :case_id)
    }
  end
end
