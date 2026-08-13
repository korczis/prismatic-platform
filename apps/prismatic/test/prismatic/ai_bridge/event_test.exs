defmodule Prismatic.AIBridge.EventTest do
  use ExUnit.Case, async: true

  alias Prismatic.AIBridge.Event

  doctest Prismatic.AIBridge.Event

  test "event carries type and payload" do
    e = Event.new(:mission_created, mission_id: "m", payload: %{a: 1})
    assert e.event_type == :mission_created
    assert e.payload == %{a: 1}
  end

  test "an event is bound to its mission" do
    e = Event.new(:mission_created, mission_id: "mission-1")
    assert e.mission_id == "mission-1"
  end
end
