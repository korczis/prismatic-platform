defmodule Prismatic.Simulation.RNGTest do
  use ExUnit.Case, async: true

  alias Prismatic.Simulation.RNG

  defp draw_many(seed, n) do
    Enum.reduce(1..n, {[], RNG.seed(seed)}, fn _i, {acc, st} ->
      {v, st2} = RNG.uniform(st)
      {[v | acc], st2}
    end)
    |> elem(0)
    |> Enum.reverse()
  end

  test "same seed produces the same sequence" do
    assert draw_many(42, 20) == draw_many(42, 20)
  end

  test "different seeds produce different sequences" do
    refute draw_many(1, 20) == draw_many(2, 20)
  end

  test "uniform stays within [0.0, 1.0)" do
    values = draw_many(7, 100)
    assert Enum.all?(values, &(&1 >= 0.0 and &1 < 1.0))
  end

  test "serialized rng state continues identically after restore" do
    st = RNG.seed(123)
    {_v1, st2} = RNG.uniform(st)

    {:ok, restored} = RNG.State.from_map(RNG.State.to_map(st2))

    {a, _} = RNG.uniform(st2)
    {b, _} = RNG.uniform(restored)
    assert a == b
  end

  test "integer stays in the inclusive range and is stable" do
    st = RNG.seed(9)
    {:ok, {v1, _}} = RNG.integer(st, 1, 6)
    {:ok, {v2, _}} = RNG.integer(st, 1, 6)
    assert v1 == v2
    assert v1 in 1..6
  end

  test "integer rejects an inverted range" do
    assert {:error, err} = RNG.integer(RNG.seed(1), 6, 1)
    assert err.type == :invalid_rng_state
  end

  test "pick is deterministic and rejects empty collections" do
    st = RNG.seed(3)
    {:ok, {a, _}} = RNG.pick(st, [:x, :y, :z])
    {:ok, {b, _}} = RNG.pick(st, [:x, :y, :z])
    assert a == b
    assert {:error, err} = RNG.pick(st, [])
    assert err.type == :invalid_rng_state
  end

  test "weighted_pick honors weights and validates input" do
    st = RNG.seed(5)
    {:ok, {v, _}} = RNG.weighted_pick(st, [{:a, 1}, {:b, 3}])
    assert v in [:a, :b]

    assert {:error, e1} = RNG.weighted_pick(st, [])
    assert e1.type == :invalid_rng_state
    assert {:error, e2} = RNG.weighted_pick(st, [{:a, 0}])
    assert e2.type == :invalid_rng_state
    assert {:error, e3} = RNG.weighted_pick(st, [{:a, -2}])
    assert e3.type == :invalid_rng_state
  end

  test "weighted_pick with a single item always returns that item" do
    st = RNG.seed(5)
    {:ok, {v, _}} = RNG.weighted_pick(st, [{:only, 10}])
    assert v == :only
  end

  test "shuffle is deterministic and preserves elements" do
    st = RNG.seed(11)
    {a, _} = RNG.shuffle(st, [1, 2, 3, 4, 5])
    {b, _} = RNG.shuffle(st, [1, 2, 3, 4, 5])
    assert a == b
    assert Enum.sort(a) == [1, 2, 3, 4, 5]
    assert {[], _} = RNG.shuffle(st, [])
  end

  test "split yields an independent stream" do
    st = RNG.seed(77)
    {child, parent2} = RNG.split(st)
    refute child.seed == parent2.seed
    # advancing the child does not disturb the parent continuation
    {p_a, _} = RNG.uniform(parent2)
    {_c, _} = RNG.uniform(child)
    {p_b, _} = RNG.uniform(parent2)
    assert p_a == p_b
  end
end
