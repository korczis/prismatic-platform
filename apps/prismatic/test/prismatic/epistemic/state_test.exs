defmodule Prismatic.Epistemic.StateTest do
  @moduledoc """
  Tests for epistemic state implementation.

  Verifies that epistemic state works correctly with finite-state
  machine transitions and conservative verdict mapping.
  """

  use ExUnit.Case, async: true
  alias Prismatic.Epistemic.State

  describe "states/0" do
    test "returns all valid epistemic states" do
      states = State.states()

      assert :unknown in states
      assert :hypothesis in states
      assert :supported in states
      assert :contested in states
      assert :compromised in states
      assert :invalid in states
      assert length(states) == 6
    end
  end

  describe "new/2" do
    test "creates new epistemic state with required fields" do
      state = State.new(:unknown)

      assert state.state == :unknown
      assert %DateTime{} = state.timestamp
      assert is_nil(state.reason)
      assert state.evidence == []
    end

    test "accepts optional fields" do
      state =
        State.new(:hypothesis,
          reason: "Initial hypothesis formed",
          confidence: 0.7,
          evidence: ["evidence1"]
        )

      assert state.state == :hypothesis
      assert state.reason == "Initial hypothesis formed"
      assert state.confidence == 0.7
      assert state.evidence == ["evidence1"]
    end
  end

  describe "transition/3" do
    test "allows valid transition from unknown to hypothesis" do
      initial = State.new(:unknown)

      {:ok, new_state} = State.transition(initial, :hypothesis, "Evidence suggests hypothesis")

      assert new_state.state == :hypothesis
      assert new_state.reason == "Evidence suggests hypothesis"
      assert %DateTime{} = new_state.timestamp
    end

    test "allows valid transition from hypothesis to supported" do
      initial = State.new(:hypothesis)

      {:ok, new_state} = State.transition(initial, :supported, "Evidence supports hypothesis")

      assert new_state.state == :supported
      assert new_state.reason == "Evidence supports hypothesis"
    end

    test "rejects invalid transition from unknown to compromised" do
      initial = State.new(:unknown)

      {:error, {:invalid_transition, :unknown, :compromised}} =
        State.transition(initial, :compromised, "Invalid")
    end

    test "rejects transition from invalid terminal state" do
      initial = State.new(:invalid)

      {:error, {:invalid_transition, :invalid, :supported}} =
        State.transition(initial, :supported, "Cannot recover from invalid")
    end

    test "allows self-transition" do
      initial = State.new(:hypothesis)

      {:ok, new_state} = State.transition(initial, :hypothesis, "Reinforcing hypothesis")

      assert new_state.state == :hypothesis
      assert new_state.reason == "Reinforcing hypothesis"
    end
  end

  describe "from_verdict/2" do
    test "maps high confidence accept to supported" do
      state = State.from_verdict(:accept, 0.9)
      assert state == :supported
    end

    test "maps medium confidence accept to hypothesis (conservative)" do
      state = State.from_verdict(:accept, 0.7)
      assert state == :hypothesis
    end

    test "maps reject to invalid" do
      state = State.from_verdict(:reject, 0.8)
      assert state == :invalid
    end

    test "maps undecidable to unknown" do
      state = State.from_verdict(:undecidable, 0.5)
      assert state == :unknown
    end

    test "maps escalate to contested" do
      state = State.from_verdict(:escalate, 0.6)
      assert state == :contested
    end

    test "maps low confidence to unknown (conservative)" do
      state = State.from_verdict(:accept, 0.2)
      assert state == :unknown
    end

    test "defaults unknown decisions to hypothesis" do
      state = State.from_verdict(:custom_decision, 0.5)
      assert state == :hypothesis
    end
  end

  describe "severity/1" do
    test "assigns correct severity levels" do
      assert State.severity(:unknown) == :medium
      assert State.severity(:hypothesis) == :low
      assert State.severity(:supported) == :low
      assert State.severity(:contested) == :high
      assert State.severity(:compromised) == :critical
      assert State.severity(:invalid) == :medium
    end
  end
end
