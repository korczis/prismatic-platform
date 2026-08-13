defmodule Prismatic.AIBridge.HandoffTest do
  use ExUnit.Case, async: true

  alias Prismatic.AIBridge.Handoff

  doctest Prismatic.AIBridge.Handoff

  test "a new handoff starts created, on attempt 1, with no response yet" do
    h = Handoff.new(:analyze)
    assert h.intent == :analyze
    assert h.status == :created
    assert h.attempt == 1
    assert h.response_payload == nil
    assert h.schema_version == Handoff.schema_version()
  end

  test "an unknown intent is rejected at construction" do
    assert_raise FunctionClauseError, fn -> Handoff.new(:not_an_intent) end
  end

  test "every declared intent constructs" do
    for intent <- Handoff.intents() do
      assert %Handoff{intent: ^intent} = Handoff.new(intent)
    end
  end

  test "each handoff gets its own correlation id unless one is supplied" do
    assert Handoff.new(:analyze).correlation_id != Handoff.new(:analyze).correlation_id
    assert Handoff.new(:analyze, correlation_id: "corr-1").correlation_id == "corr-1"
  end

  test "causation_id is carried for lineage" do
    parent = Handoff.new(:analyze)
    child = Handoff.new(:implement, causation_id: parent.id)
    assert child.causation_id == parent.id
  end

  test "fingerprint is stable for the same mission/intent/target" do
    attrs = [mission_id: "m1", to_participant_id: "p1"]

    assert Handoff.fingerprint(Handoff.new(:analyze, attrs)) ==
             Handoff.fingerprint(Handoff.new(:analyze, attrs))
  end

  test "fingerprint distinguishes intent, mission and target" do
    # Dedup keys off this, so a collision would silently drop a distinct handoff.
    base = Handoff.new(:analyze, mission_id: "m1", to_participant_id: "p1")

    refute Handoff.fingerprint(base) ==
             Handoff.fingerprint(Handoff.new(:review, mission_id: "m1", to_participant_id: "p1"))

    refute Handoff.fingerprint(base) ==
             Handoff.fingerprint(Handoff.new(:analyze, mission_id: "m2", to_participant_id: "p1"))

    refute Handoff.fingerprint(base) ==
             Handoff.fingerprint(Handoff.new(:analyze, mission_id: "m1", to_participant_id: "p2"))
  end

  test "fingerprint ignores the handoff's own id" do
    attrs = [mission_id: "m1", to_participant_id: "p1"]
    a = Handoff.new(:analyze, attrs ++ [id: "id-a"])
    b = Handoff.new(:analyze, attrs ++ [id: "id-b"])
    assert Handoff.fingerprint(a) == Handoff.fingerprint(b)
  end
end
