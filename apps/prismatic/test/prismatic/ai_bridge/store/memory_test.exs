defmodule Prismatic.AIBridge.Store.MemoryTest do
  use ExUnit.Case, async: true

  alias Prismatic.AIBridge.Event
  alias Prismatic.AIBridge.Mission
  alias Prismatic.AIBridge.Store.Memory

  setup do
    {:ok, ref} = Memory.start_link()
    {:ok, ref: ref}
  end

  test "missions round-trip and unknown ids report :error", %{ref: ref} do
    mission = Mission.new(title: "m")
    :ok = Memory.put_mission(ref, mission)

    assert {:ok, ^mission} = Memory.fetch_mission(ref, mission.id)
    assert :error = Memory.fetch_mission(ref, "no-such-mission")
    assert Memory.list_missions(ref) == [mission]
  end

  test "put_mission on the same id replaces rather than duplicates", %{ref: ref} do
    mission = Mission.new(title: "m")
    :ok = Memory.put_mission(ref, mission)
    :ok = Memory.put_mission(ref, %{mission | title: "renamed"})

    assert [%{title: "renamed"}] = Memory.list_missions(ref)
  end

  test "events are append-only with a monotonic sequence", %{ref: ref} do
    for n <- 1..3 do
      :ok =
        Memory.append_event(ref, Event.new(:mission_created, mission_id: "m", payload: %{n: n}))
    end

    events = Memory.list_events(ref, "m")
    assert Enum.map(events, & &1.sequence) == [0, 1, 2]
    assert Enum.map(events, & &1.payload) == [%{n: 1}, %{n: 2}, %{n: 3}]
  end

  test "events are scoped to their mission", %{ref: ref} do
    :ok = Memory.append_event(ref, Event.new(:mission_created, mission_id: "a"))
    :ok = Memory.append_event(ref, Event.new(:mission_created, mission_id: "b"))

    assert length(Memory.list_events(ref, "a")) == 1
    assert Memory.list_events(ref, "unknown") == []
  end

  test "collections accumulate per mission and per collection", %{ref: ref} do
    :ok = Memory.put(ref, "m", :claims, :first)
    :ok = Memory.put(ref, "m", :claims, :second)
    :ok = Memory.put(ref, "m", :gates, :gate)
    :ok = Memory.put(ref, "other", :claims, :elsewhere)

    assert Memory.list(ref, "m", :claims) == [:first, :second]
    assert Memory.list(ref, "m", :gates) == [:gate]
    assert Memory.list(ref, "other", :claims) == [:elsewhere]
    assert Memory.list(ref, "m", :artifacts) == []
  end

  test "replace/4 overwrites a collection wholesale", %{ref: ref} do
    # The orchestrator uses this to swap claims for their verified versions;
    # appending instead would leave both copies in the evidence package.
    :ok = Memory.put(ref, "m", :claims, :unverified)
    :ok = Memory.replace(ref, "m", :claims, [:verified])

    assert Memory.list(ref, "m", :claims) == [:verified]
  end

  test "two stores do not share state", %{ref: ref} do
    {:ok, other} = Memory.start_link()
    :ok = Memory.put_mission(ref, Mission.new(title: "m"))

    assert Memory.list_missions(other) == []
  end
end
