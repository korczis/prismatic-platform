defmodule Prismatic.Simulation.State do
  @moduledoc """
  The generic, scenario-neutral authoritative state of a simulation timeline.

  The kernel owns the envelope fields (`sequence`, `logical_time`, `status`,
  `rng_state`); the scenario owns the opaque `data` map. The kernel never
  assumes anything about the shape of `data`.

  `metadata` holds non-authoritative annotations and is **excluded** from the
  state hash. Only `simulation_id`, `sequence`, `logical_time`, `status`,
  `rng_state` and `data` are hashed (see `Prismatic.Simulation.StateHash`).
  """

  alias Prismatic.Simulation.RNG

  @schema_version 1

  @type status :: :initialized | :running | :paused | :completed | :failed

  @type t :: %__MODULE__{
          simulation_id: String.t(),
          sequence: non_neg_integer(),
          logical_time: non_neg_integer(),
          status: status(),
          rng_state: RNG.State.t(),
          data: map(),
          metadata: map(),
          schema_version: pos_integer()
        }

  @enforce_keys [:simulation_id, :rng_state]
  defstruct simulation_id: nil,
            sequence: 0,
            logical_time: 0,
            status: :initialized,
            rng_state: nil,
            data: %{},
            metadata: %{},
            schema_version: @schema_version

  @doc "The state schema version."
  @spec schema_version() :: pos_integer()
  def schema_version, do: @schema_version

  @doc """
  Build an initial state for a simulation.

  ## Examples

      iex> rng = Prismatic.Simulation.RNG.seed(1)
      iex> s = Prismatic.Simulation.State.new("sim-1", rng, %{counter: 0})
      iex> {s.sequence, s.status}
      {0, :initialized}
  """
  @spec new(String.t(), RNG.State.t(), map(), keyword()) :: t()
  def new(simulation_id, %RNG.State{} = rng_state, data \\ %{}, opts \\ [])
      when is_binary(simulation_id) and is_map(data) do
    %__MODULE__{
      simulation_id: simulation_id,
      sequence: Keyword.get(opts, :sequence, 0),
      logical_time: Keyword.get(opts, :logical_time, 0),
      status: Keyword.get(opts, :status, :initialized),
      rng_state: rng_state,
      data: data,
      metadata: Keyword.get(opts, :metadata, %{})
    }
  end
end
