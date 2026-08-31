defmodule Prismatic.AIBridge.ParticipantTest do
  use ExUnit.Case, async: true

  alias Prismatic.AIBridge.Participant

  doctest Prismatic.AIBridge.Participant

  test "capable?/2 is the dispatch guard: it answers only for declared capabilities" do
    # The orchestrator must not dispatch an intent to a participant lacking the
    # matching capability, so an undeclared capability has to read as false
    # rather than as "unknown".
    p = Participant.new(:openai_responses, capabilities: [:analyze, :review])

    assert Participant.capable?(p, :analyze)
    assert Participant.capable?(p, :review)
    refute Participant.capable?(p, :approve_merge)
    refute Participant.capable?(p, :modify_repository)
  end

  test "a participant declares no capabilities by default" do
    p = Participant.new(:human)
    assert p.capabilities == []
    refute Participant.capable?(p, :analyze)
  end

  test "an unknown participant type is rejected at construction" do
    assert_raise FunctionClauseError, fn -> Participant.new(:not_a_real_type) end
  end

  test "every declared type constructs" do
    for type <- Participant.types() do
      assert %Participant{type: ^type} = Participant.new(type)
    end
  end

  test "defaults to the lowest useful trust level and carries an id" do
    p = Participant.new(:system)
    assert p.trust_level == 1
    assert is_binary(p.id)
  end

  test "capabilities/0 lists the canonical bus vocabulary once" do
    caps = Participant.capabilities()
    assert caps == Enum.uniq(caps)
    assert Enum.all?(caps, &is_atom/1)
    assert :implement in caps and :approve_merge in caps
  end
end
