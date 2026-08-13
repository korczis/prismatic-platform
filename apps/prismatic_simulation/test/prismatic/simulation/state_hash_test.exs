defmodule Prismatic.Simulation.StateHashTest do
  use ExUnit.Case, async: true

  alias Prismatic.Simulation.RNG
  alias Prismatic.Simulation.State
  alias Prismatic.Simulation.StateHash

  defp state(data, opts \\ []) do
    State.new("sim", RNG.seed(1), data, opts)
  end

  test "identical state produces identical hashes" do
    assert StateHash.compute(state(%{a: 1})) == StateHash.compute(state(%{a: 1}))
  end

  test "map insertion order does not affect the hash" do
    a = state(%{a: 1, b: 2, c: 3})
    b = state(Enum.into([{:c, 3}, {:b, 2}, {:a, 1}], %{}))
    assert StateHash.equal?(StateHash.compute(a), StateHash.compute(b))
  end

  test "different data changes the hash" do
    refute StateHash.equal?(StateHash.compute(state(%{a: 1})), StateHash.compute(state(%{a: 2})))
  end

  test "sequence and status participate in the hash" do
    base = state(%{a: 1})
    seq = %State{base | sequence: 5}
    refute StateHash.equal?(StateHash.compute(base), StateHash.compute(seq))
  end

  test "metadata is excluded from the hash" do
    a = state(%{a: 1}, metadata: %{note: "one"})
    b = state(%{a: 1}, metadata: %{note: "two"})
    assert StateHash.equal?(StateHash.compute(a), StateHash.compute(b))
  end

  test "hash carries algorithm and format version" do
    hash = StateHash.compute(state(%{a: 1}))
    assert hash.algorithm == :sha256
    assert hash.format_version == 1
    assert is_binary(hash.value)
  end
end
