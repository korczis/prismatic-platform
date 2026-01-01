defmodule PrismaticPrisc.Audit.EventStoreTest do
  @moduledoc """
  Tests for PriSC Event Store.

  Validates:
  - Event appending and retrieval
  - Hash chain integrity
  - Event replay functionality
  - Query operations
  """

  use ExUnit.Case, async: false
  alias PrismaticPrisc.Audit.EventStore

  setup do
    start_supervised!(EventStore)
    :ok
  end

  describe "event appending" do
    test "append/1 adds event to store" do
      EventStore.append(%{type: :test_event, data: %{key: "value"}})

      # Give async cast time to complete
      Process.sleep(10)

      events = EventStore.get_all()
      assert length(events) == 1
      assert hd(events).type == :test_event
    end

    test "log/1 is alias for append/1" do
      EventStore.log(%{type: :logged_event, data: %{}})

      Process.sleep(10)

      events = EventStore.get_all()
      assert length(events) == 1
      assert hd(events).type == :logged_event
    end

    test "events have timestamps" do
      EventStore.append(%{type: :timestamped, data: %{}})
      Process.sleep(10)

      [event] = EventStore.get_all()
      assert %DateTime{} = event.timestamp
    end

    test "events have hash chain" do
      EventStore.append(%{type: :first, data: %{}})
      EventStore.append(%{type: :second, data: %{}})
      Process.sleep(20)

      events = EventStore.get_all()
      assert length(events) == 2

      [first, second] = events
      assert first.hash != second.hash
      assert second.previous_hash == first.hash
    end
  end

  describe "event retrieval" do
    setup do
      # Add some test events
      for i <- 1..5 do
        EventStore.append(%{type: :"event_#{i}", data: %{index: i}})
        Process.sleep(5)
      end

      Process.sleep(20)
      :ok
    end

    test "get_all/0 returns all events" do
      events = EventStore.get_all()
      assert length(events) == 5
    end

    test "get_recent/1 returns last N events" do
      events = EventStore.get_recent(3)
      assert length(events) == 3
    end

    test "events are in chronological order" do
      events = EventStore.get_all()

      timestamps = Enum.map(events, & &1.timestamp)
      assert timestamps == Enum.sort(timestamps, DateTime)
    end
  end

  describe "hash chain integrity" do
    test "verify_integrity/0 passes for valid chain" do
      EventStore.append(%{type: :a, data: %{}})
      EventStore.append(%{type: :b, data: %{}})
      EventStore.append(%{type: :c, data: %{}})
      Process.sleep(30)

      assert :ok = EventStore.verify_integrity()
    end

    test "current_hash/0 returns latest hash" do
      hash1 = EventStore.current_hash()
      assert is_binary(hash1)

      EventStore.append(%{type: :new, data: %{}})
      Process.sleep(10)

      hash2 = EventStore.current_hash()
      assert hash2 != hash1
    end
  end

  describe "event replay" do
    test "replay_from/1 reconstructs state" do
      now = DateTime.utc_now()

      EventStore.append(%{type: :initialized, data: %{state: :alive, at: now}})
      EventStore.append(%{type: :heartbeat_received, data: %{}})
      Process.sleep(20)

      {:ok, state} = EventStore.replay_from(DateTime.add(now, -3600, :second))

      assert is_map(state)
      assert Map.has_key?(state, :state)
    end

    test "get_since/1 filters by timestamp" do
      # Add events with slight delay
      EventStore.append(%{type: :old, data: %{}})
      Process.sleep(50)

      cutoff = DateTime.utc_now()
      Process.sleep(10)

      EventStore.append(%{type: :new, data: %{}})
      Process.sleep(20)

      recent = EventStore.get_since(cutoff)

      # Should only include events after cutoff
      types = Enum.map(recent, & &1.type)
      assert :new in types
      refute :old in types
    end
  end

  describe "event types" do
    test "state_transition events" do
      EventStore.append(%{
        type: :state_transition,
        data: %{from: :alive, to: :pending}
      })

      Process.sleep(10)

      [event] = EventStore.get_all()
      assert event.type == :state_transition
      assert event.data.from == :alive
      assert event.data.to == :pending
    end

    test "heartbeat_received events" do
      EventStore.append(%{
        type: :heartbeat_received,
        data: %{heartbeat_type: :git_commit, signature: "abc"}
      })

      Process.sleep(10)

      [event] = EventStore.get_all()
      assert event.type == :heartbeat_received
    end

    test "guardian_pause events" do
      EventStore.append(%{
        type: :guardian_pause,
        data: %{guardian: :linh, reason: "Review needed"}
      })

      Process.sleep(10)

      [event] = EventStore.get_all()
      assert event.type == :guardian_pause
    end

    test "grand_finale_triggered events" do
      EventStore.append(%{
        type: :grand_finale_triggered,
        data: %{initiated_by: "system"}
      })

      Process.sleep(10)

      [event] = EventStore.get_all()
      assert event.type == :grand_finale_triggered
    end
  end
end
