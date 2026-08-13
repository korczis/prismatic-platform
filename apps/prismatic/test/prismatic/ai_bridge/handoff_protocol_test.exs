defmodule Prismatic.AIBridge.HandoffProtocolTest do
  use ExUnit.Case, async: true

  alias Prismatic.AIBridge.Handoff
  alias Prismatic.AIBridge.HandoffProtocol
  alias Prismatic.AIBridge.ID
  alias Prismatic.AIBridge.Mission
  alias Prismatic.AIBridge.Participant

  doctest Prismatic.AIBridge.HandoffProtocol

  setup do
    mission = Mission.new(title: "t", description: "obj", acceptance_criteria: ["c"])
    from = Participant.new(:system)
    to = Participant.new(:openai_responses)
    handoff = Handoff.new(:analyze, mission_id: mission.id)
    {:ok, payload: HandoffProtocol.build_request(handoff, mission, from, to)}
  end

  test "valid request passes", %{payload: payload} do
    assert :ok = HandoffProtocol.validate_request(payload)
  end

  test "the request carries the handoff attempt so a provider can spot a retry" do
    # MockClaude reads request["attempt"]; without it in the payload the field
    # read as "first attempt" by absence rather than by statement.
    mission = Mission.new(title: "t")
    handoff = %{Handoff.new(:implement, mission_id: mission.id) | attempt: 3}

    payload =
      HandoffProtocol.build_request(
        handoff,
        mission,
        Participant.new(:system),
        Participant.new(:claude_code)
      )

    assert payload["attempt"] == 3
    assert :ok = HandoffProtocol.validate_request(payload)
  end

  test "an unlimited budget dimension is omitted rather than sent as null" do
    # The schema types the budget fields integer/number with no null, so a
    # mission using Budget's documented unlimited (nil) value used to fail
    # validation on its first dispatch.
    mission = Mission.new(title: "t", budget: [max_cost: nil, max_turns: 4])

    payload =
      HandoffProtocol.build_request(
        Handoff.new(:analyze, mission_id: mission.id),
        mission,
        Participant.new(:system),
        Participant.new(:openai_responses)
      )

    refute Map.has_key?(payload["budgets"], "max_cost")
    assert payload["budgets"]["max_turns"] == 4
    assert :ok = HandoffProtocol.validate_request(payload)
  end

  test "missing required field is rejected", %{payload: payload} do
    broken = Map.delete(payload, "intent")
    assert {:error, {:schema_invalid, _}} = HandoffProtocol.validate_request(broken)
  end

  test "unknown major schema version is rejected", %{payload: payload} do
    future = Map.put(payload, "schema_version", "2.0.0")
    assert {:error, {:unsupported_schema_major, "2"}} = HandoffProtocol.validate_request(future)
  end

  test "non-map payload is rejected" do
    assert {:error, :payload_not_a_map} = HandoffProtocol.validate_request("nope")
  end

  test "invalid intent enum is rejected", %{payload: payload} do
    bad = Map.put(payload, "intent", "definitely_not_an_intent")
    assert {:error, {:schema_invalid, _}} = HandoffProtocol.validate_request(bad)
  end

  test "response schema validates a well-formed response" do
    response = %{
      "schema_version" => "1.0.0",
      "handoff_id" => ID.generate(),
      "mission_id" => ID.generate(),
      "status" => "completed",
      "summary" => "done"
    }

    assert :ok = HandoffProtocol.validate_response(response)
    assert {:error, _} = HandoffProtocol.validate_response(Map.put(response, "status", "weird"))
  end
end
