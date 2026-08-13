defmodule Prismatic.Simulation.RNG do
  @moduledoc """
  Deterministic, explicitly-threaded pseudo-random number generator.

  ## Why not `:rand`

  The kernel forbids process-global randomness (`:rand.uniform/0` and friends)
  because it is invisible, non-replayable, and its internal state is not cleanly
  serializable. This module implements **SplitMix64** — a small, well-documented
  algorithm whose entire state is a single 64-bit integer. That makes it:

    * deterministic — same seed + same call order ⇒ same values,
    * replay-safe — state is reconstructed exactly from a snapshot,
    * serializable — no funs or references in the state term,
    * splittable — `split/1` derives an independent stream.

  ## Threading contract

  Every operation takes the current `t:Prismatic.Simulation.RNG.State.t/0` and
  returns a **new** state. State advancement is never hidden. Fallible
  operations (`integer/3`, `pick/2`, `weighted_pick/2`) return
  `{:ok, {value, next_state}} | {:error, Error.t}`; total operations
  (`uniform/1`, `shuffle/2`, `split/1`) return `{value, next_state}`.

  ## Algorithm reference

  SplitMix64 (Steele, Lea & Flood, 2014). Golden-gamma increment
  `0x9E3779B97F4A7C15`; output mix constants `0xBF58476D1CE4E5B9` and
  `0x94D049BB133111EB`. All arithmetic is performed modulo 2^64.
  """

  import Bitwise

  alias Prismatic.Simulation.Error
  alias Prismatic.Simulation.RNG.State

  @mask64 0xFFFFFFFFFFFFFFFF
  @gamma 0x9E3779B97F4A7C15
  @c1 0xBF58476D1CE4E5B9
  @c2 0x94D049BB133111EB
  @two_pow_64 0x1_0000_0000_0000_0000

  @doc """
  Create an RNG state from an integer seed.

  ## Examples

      iex> s = Prismatic.Simulation.RNG.seed(42)
      iex> s.algorithm
      :splitmix64
      iex> s.seed
      42
  """
  @spec seed(integer()) :: State.t()
  def seed(seed) when is_integer(seed) do
    %State{algorithm: :splitmix64, seed: seed, state: seed &&& @mask64}
  end

  @doc """
  Draw the next raw unsigned 64-bit integer and advance the state.

  ## Examples

      iex> s = Prismatic.Simulation.RNG.seed(1)
      iex> {v, s2} = Prismatic.Simulation.RNG.next_u64(s)
      iex> is_integer(v) and v >= 0
      true
      iex> s2.state != s.state
      true
  """
  @spec next_u64(State.t()) :: {non_neg_integer(), State.t()}
  def next_u64(%State{state: s} = st) do
    next = s + @gamma &&& @mask64
    z0 = next
    z1 = mul64(bxor(z0, z0 >>> 30), @c1)
    z2 = mul64(bxor(z1, z1 >>> 27), @c2)
    z3 = bxor(z2, z2 >>> 31)
    {z3, %State{st | state: next}}
  end

  @doc """
  Return a float uniformly distributed in the half-open interval `[0.0, 1.0)`.

  ## Examples

      iex> s = Prismatic.Simulation.RNG.seed(1)
      iex> {f, _s2} = Prismatic.Simulation.RNG.uniform(s)
      iex> f >= 0.0 and f < 1.0
      true
  """
  @spec uniform(State.t()) :: {float(), State.t()}
  def uniform(%State{} = st) do
    {u, st2} = next_u64(st)
    {u / @two_pow_64, st2}
  end

  @doc """
  Return an integer uniformly distributed in the inclusive range `min..max`.

  Returns `{:error, Error.t}` when `min > max`.

  ## Examples

      iex> s = Prismatic.Simulation.RNG.seed(1)
      iex> {:ok, {n, _s2}} = Prismatic.Simulation.RNG.integer(s, 1, 6)
      iex> n in 1..6
      true

      iex> s = Prismatic.Simulation.RNG.seed(1)
      iex> {:error, err} = Prismatic.Simulation.RNG.integer(s, 6, 1)
      iex> err.type
      :invalid_rng_state
  """
  @spec integer(State.t(), integer(), integer()) ::
          {:ok, {integer(), State.t()}} | {:error, Error.t()}
  def integer(%State{} = st, min, max) when is_integer(min) and is_integer(max) do
    if min > max do
      {:error,
       Error.new(:invalid_rng_state, "integer/3 requires min <= max", %{min: min, max: max})}
    else
      span = max - min + 1
      {u, st2} = next_u64(st)
      {:ok, {min + rem(u, span), st2}}
    end
  end

  @doc """
  Pick one element uniformly from an enumerable.

  Returns `{:error, Error.t}` for an empty enumerable.

  ## Examples

      iex> s = Prismatic.Simulation.RNG.seed(1)
      iex> {:ok, {v, _}} = Prismatic.Simulation.RNG.pick(s, [:a, :b, :c])
      iex> v in [:a, :b, :c]
      true
  """
  @spec pick(State.t(), Enumerable.t()) :: {:ok, {term(), State.t()}} | {:error, Error.t()}
  def pick(%State{} = st, enumerable) do
    list = Enum.to_list(enumerable)

    case list do
      [] ->
        {:error, Error.new(:invalid_rng_state, "cannot pick from an empty collection", %{})}

      _ ->
        {:ok, {index, st2}} = integer(st, 0, length(list) - 1)
        {:ok, {Enum.at(list, index), st2}}
    end
  end

  @doc """
  Pick one item from a list of `{item, weight}` pairs, proportional to weight.

  All weights must be numbers greater than zero and the list must be non-empty,
  otherwise an `{:error, Error.t}` is returned.

  ## Examples

      iex> s = Prismatic.Simulation.RNG.seed(1)
      iex> {:ok, {v, _}} = Prismatic.Simulation.RNG.weighted_pick(s, [{:a, 1}, {:b, 3}])
      iex> v in [:a, :b]
      true

      iex> s = Prismatic.Simulation.RNG.seed(1)
      iex> {:error, err} = Prismatic.Simulation.RNG.weighted_pick(s, [{:a, -1}])
      iex> err.type
      :invalid_rng_state
  """
  @spec weighted_pick(State.t(), [{term(), number()}]) ::
          {:ok, {term(), State.t()}} | {:error, Error.t()}
  def weighted_pick(%State{} = st, weighted) when is_list(weighted) do
    cond do
      weighted == [] ->
        {:error, Error.new(:invalid_rng_state, "weighted_pick requires a non-empty list", %{})}

      not valid_weights?(weighted) ->
        {:error,
         Error.new(:invalid_rng_state, "weighted_pick requires positive numeric weights", %{})}

      true ->
        total = Enum.reduce(weighted, 0, fn {_item, w}, acc -> acc + w end)
        {u, st2} = uniform(st)
        target = u * total
        {:ok, {select_weighted(weighted, target), st2}}
    end
  end

  @doc """
  Return a deterministically shuffled list (Fisher–Yates).

  An empty enumerable yields `{[], state}`.

  ## Examples

      iex> s = Prismatic.Simulation.RNG.seed(1)
      iex> {shuffled, _} = Prismatic.Simulation.RNG.shuffle(s, [1, 2, 3, 4])
      iex> Enum.sort(shuffled)
      [1, 2, 3, 4]
  """
  @spec shuffle(State.t(), Enumerable.t()) :: {list(), State.t()}
  def shuffle(%State{} = st, enumerable) do
    list = Enum.to_list(enumerable)
    do_shuffle(list, [], st)
  end

  @doc """
  Split the RNG into an independent child stream.

  Returns `{child_state, next_parent_state}`. The child is seeded from the next
  raw draw of the parent, so parent and child advance independently.

  ## Examples

      iex> s = Prismatic.Simulation.RNG.seed(1)
      iex> {child, parent2} = Prismatic.Simulation.RNG.split(s)
      iex> child.seed != parent2.seed
      true
  """
  @spec split(State.t()) :: {State.t(), State.t()}
  def split(%State{} = st) do
    {child_seed, st2} = next_u64(st)
    {seed(child_seed), st2}
  end

  # --- internals ---------------------------------------------------------

  defp mul64(a, b), do: a * b &&& @mask64

  defp valid_weights?(weighted) do
    Enum.all?(weighted, fn
      {_item, w} when is_number(w) and w > 0 -> true
      _ -> false
    end)
  end

  defp select_weighted([{item, _w}], _target), do: item

  defp select_weighted([{item, w} | rest], target) do
    if target < w do
      item
    else
      select_weighted(rest, target - w)
    end
  end

  defp do_shuffle([], acc, st), do: {Enum.reverse(acc), st}

  defp do_shuffle(remaining, acc, st) do
    {:ok, {index, st2}} = integer(st, 0, length(remaining) - 1)
    {picked, rest} = List.pop_at(remaining, index)
    do_shuffle(rest, [picked | acc], st2)
  end
end
