defmodule Prismatic.Simulation.StateTest do
  use ExUnit.Case, async: true

  alias Prismatic.Simulation.RNG
  alias Prismatic.Simulation.State
  alias Prismatic.Simulation.StateHash

  defp rng, do: RNG.seed(1)

  describe "new/4" do
    test "starts a timeline at sequence 0, logical time 0, status :initialized" do
      s = State.new("sim-1", rng(), %{counter: 0})

      assert s.simulation_id == "sim-1"
      assert s.sequence == 0
      assert s.logical_time == 0
      assert s.status == :initialized
      assert s.data == %{counter: 0}
    end

    test "data and metadata default to empty maps" do
      s = State.new("sim-1", rng())

      assert s.data == %{}
      assert s.metadata == %{}
    end

    test "opts override sequence, logical_time, status and metadata" do
      s =
        State.new("sim-1", rng(), %{},
          sequence: 7,
          logical_time: 3,
          status: :running,
          metadata: %{note: "resumed"}
        )

      assert s.sequence == 7
      assert s.logical_time == 3
      assert s.status == :running
      assert s.metadata == %{note: "resumed"}
    end

    test "stamps the current schema version" do
      assert State.new("sim-1", rng()).schema_version == State.schema_version()
    end

    test "requires a binary simulation id, a real RNG state, and a map for data" do
      assert_raise FunctionClauseError, fn -> State.new(:not_a_binary, rng()) end
      assert_raise FunctionClauseError, fn -> State.new("sim-1", %{not: :an_rng_state}) end
      assert_raise FunctionClauseError, fn -> State.new("sim-1", rng(), not: :a_map) end
    end
  end

  describe "enforced keys" do
    test "simulation_id and rng_state cannot be omitted" do
      assert_raise ArgumentError, fn -> struct!(State, %{simulation_id: "s"}) end
      assert_raise ArgumentError, fn -> struct!(State, %{rng_state: RNG.seed(1)}) end
    end
  end

  describe "metadata is not authoritative" do
    # The moduledoc promises metadata is excluded from the hash. If that ever
    # stops being true, two states that differ only in an annotation would be
    # treated as divergent history.
    test "changing metadata does not change the state hash" do
      s = State.new("sim-1", rng(), %{counter: 0})
      annotated = %{s | metadata: %{note: "anything at all"}}

      assert StateHash.compute(s) == StateHash.compute(annotated)
    end

    test "changing data does change the state hash" do
      s = State.new("sim-1", rng(), %{counter: 0})

      refute StateHash.compute(s) == StateHash.compute(%{s | data: %{counter: 1}})
    end
  end

  describe "schema_version/0" do
    test "is a positive integer" do
      assert is_integer(State.schema_version())
      assert State.schema_version() > 0
    end
  end
end
