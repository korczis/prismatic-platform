defmodule Prismatic.Simulation.StateHash do
  @moduledoc """
  Stable, canonical hashing of authoritative simulation state.

  ## What is hashed

  Only the **authoritative** parts of `t:Prismatic.Simulation.State.t/0`:
  `simulation_id`, `sequence`, `logical_time`, `status`, the serialized
  `rng_state`, and the scenario `data`. Non-authoritative fields (`metadata`)
  and all wall-clock timestamps, PIDs, and references are excluded.

  ## Canonical encoding

  The hashable term is encoded with `:erlang.term_to_binary/2` using the
  `:deterministic` option, which guarantees that logically-equal terms — in
  particular maps regardless of internal key insertion order — produce identical
  binaries. The digest algorithm is SHA-256. Both are pinned via `format_version`
  so a future change to the hashing scheme is detectable rather than silent.
  """

  alias Prismatic.Simulation.RNG
  alias Prismatic.Simulation.State

  @algorithm :sha256
  @format_version 1

  @type t :: %{algorithm: :sha256, format_version: pos_integer(), value: binary()}

  @doc """
  Compute the canonical hash of a simulation state.

  ## Examples

      iex> rng = Prismatic.Simulation.RNG.seed(1)
      iex> a = Prismatic.Simulation.State.new("s", rng, %{b: 1, a: 2})
      iex> b = Prismatic.Simulation.State.new("s", rng, %{a: 2, b: 1})
      iex> Prismatic.Simulation.StateHash.compute(a) == Prismatic.Simulation.StateHash.compute(b)
      true
  """
  @spec compute(State.t()) :: t()
  def compute(%State{} = state) do
    canonical = %{
      simulation_id: state.simulation_id,
      sequence: state.sequence,
      logical_time: state.logical_time,
      status: state.status,
      rng_state: RNG.State.to_map(state.rng_state),
      data: state.data
    }

    value = :crypto.hash(@algorithm, :erlang.term_to_binary(canonical, [:deterministic]))
    %{algorithm: @algorithm, format_version: @format_version, value: value}
  end

  @doc """
  Return whether two computed hashes are equal.

  ## Examples

      iex> rng = Prismatic.Simulation.RNG.seed(1)
      iex> s = Prismatic.Simulation.State.new("s", rng)
      iex> Prismatic.Simulation.StateHash.equal?(Prismatic.Simulation.StateHash.compute(s), Prismatic.Simulation.StateHash.compute(s))
      true
  """
  @spec equal?(t(), t()) :: boolean()
  def equal?(a, b), do: a == b
end
