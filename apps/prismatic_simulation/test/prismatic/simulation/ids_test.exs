defmodule Prismatic.Simulation.IdsTest do
  use ExUnit.Case, async: true

  alias Prismatic.Simulation.Ids

  # Replay stability is the whole point of this module: replaying a simulation
  # must reproduce byte-identical event IDs, so nothing here may depend on
  # wall-clock time, randomness, or process state.
  describe "event_id/2 determinism" do
    test "the same inputs always give the same id" do
      assert Ids.event_id("sim-1", 1) == Ids.event_id("sim-1", 1)
    end

    test "different sequences give different ids" do
      refute Ids.event_id("sim-1", 1) == Ids.event_id("sim-1", 2)
    end

    test "different simulations give different ids at the same sequence" do
      refute Ids.event_id("sim-1", 1) == Ids.event_id("sim-2", 1)
    end

    test "sequence 0 is accepted (states are sequence-0)" do
      assert is_binary(Ids.event_id("sim-1", 0))
    end

    test "a negative sequence is rejected rather than silently hashed" do
      assert_raise FunctionClauseError, fn -> Ids.event_id("sim-1", -1) end
    end
  end

  describe "simulation_id/2 determinism" do
    test "the same scenario and seed give the same id" do
      assert Ids.simulation_id("counter", 7) == Ids.simulation_id("counter", 7)
    end

    test "a different seed gives a different id" do
      refute Ids.simulation_id("counter", 7) == Ids.simulation_id("counter", 8)
    end

    test "a different scenario gives a different id at the same seed" do
      refute Ids.simulation_id("counter", 7) == Ids.simulation_id("other", 7)
    end
  end

  describe "branch_id/3 determinism" do
    test "the same parent, fork point and seed give the same id" do
      assert Ids.branch_id("parent", 5, 99) == Ids.branch_id("parent", 5, 99)
    end

    test "each input independently changes the id" do
      base = Ids.branch_id("parent", 5, 99)

      refute base == Ids.branch_id("other", 5, 99)
      refute base == Ids.branch_id("parent", 6, 99)
      refute base == Ids.branch_id("parent", 5, 100)
    end
  end

  describe "format" do
    test "ids are canonical 8-4-4-4-12 lowercase hex" do
      for id <- [
            Ids.event_id("sim-1", 1),
            Ids.simulation_id("counter", 7),
            Ids.branch_id("parent", 5, 99)
          ] do
        assert id =~ ~r/\A[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\z/
      end
    end
  end

  # The inputs are joined with a delimiter precisely so that adjacent fields
  # cannot be shifted between each other to collide. Without the delimiter,
  # ("sim-1", 12) and ("sim-11", 2) would hash the same bytes.
  describe "delimiting" do
    test "concatenation-ambiguous inputs do not collide" do
      refute Ids.event_id("sim-1", 12) == Ids.event_id("sim-11", 2)
      refute Ids.branch_id("a", 11, 2) == Ids.branch_id("a", 1, 12)
    end
  end
end
