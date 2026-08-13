defmodule Prismatic.Simulation.RNG.State do
  @moduledoc """
  Serializable state of the deterministic simulation RNG.

  The state is a single 64-bit integer (`state`) plus the originating `seed`
  and a pinned `algorithm` tag. It contains no function references, PIDs, or
  other non-serializable terms, so it survives `term_to_binary` round-trips and
  can be embedded in snapshots and event payloads without loss of continuation.

  See `Prismatic.Simulation.RNG` for the algorithm (SplitMix64) and API.
  """

  @format_version 1

  @type t :: %__MODULE__{
          algorithm: :splitmix64,
          seed: integer(),
          state: non_neg_integer(),
          format_version: pos_integer()
        }

  @enforce_keys [:algorithm, :seed, :state]
  defstruct algorithm: :splitmix64, seed: 0, state: 0, format_version: @format_version

  @doc "The serialization format version for the RNG state."
  @spec format_version() :: pos_integer()
  def format_version, do: @format_version

  @doc """
  Serialize the RNG state to a plain map (for snapshots / persistence).

  ## Examples

      iex> s = %Prismatic.Simulation.RNG.State{algorithm: :splitmix64, seed: 7, state: 7}
      iex> Prismatic.Simulation.RNG.State.to_map(s)
      %{algorithm: :splitmix64, seed: 7, state: 7, format_version: 1}
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = s) do
    %{
      algorithm: s.algorithm,
      seed: s.seed,
      state: s.state,
      format_version: s.format_version
    }
  end

  @doc """
  Rebuild an RNG state from a serialized map, validating its shape and version.
  """
  @spec from_map(map()) :: {:ok, t()} | {:error, Prismatic.Simulation.Error.t()}
  def from_map(%{algorithm: :splitmix64, seed: seed, state: state} = map)
      when is_integer(seed) and is_integer(state) and state >= 0 do
    version = Map.get(map, :format_version, @format_version)

    if version == @format_version do
      {:ok,
       %__MODULE__{algorithm: :splitmix64, seed: seed, state: state, format_version: version}}
    else
      {:error,
       Prismatic.Simulation.Error.new(
         :invalid_rng_state,
         "unsupported RNG state format version",
         %{format_version: version, supported: @format_version}
       )}
    end
  end

  def from_map(other) do
    {:error,
     Prismatic.Simulation.Error.new(:invalid_rng_state, "malformed RNG state", %{
       given: inspect(other)
     })}
  end
end
