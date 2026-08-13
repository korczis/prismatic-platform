defmodule Prismatic.Simulation.Replay do
  @moduledoc """
  Pure reconstruction of simulation state from authoritative inputs.

  Replay **only applies existing facts** — it never calls `decide/3` and never
  emits new events. State is authoritative from either:

    * genesis: `(scenario, config, seed)` → the sequence-0 initial state, or
    * a verified snapshot at some sequence,

  plus the ordered event suffix applied via `Prismatic.Simulation.Reducer`.

  The store-aware orchestration (loading snapshots and event ranges) lives in
  `Prismatic.Simulation`; this module holds the pure kernel of replay.
  """

  alias Prismatic.Simulation.Error
  alias Prismatic.Simulation.Event
  alias Prismatic.Simulation.Reducer
  alias Prismatic.Simulation.RNG
  alias Prismatic.Simulation.State

  @doc """
  Reconstruct the genesis (sequence-0) state for a simulation.

  The scenario supplies the initial `data`/`rng`; the kernel stamps the
  authoritative `simulation_id` and `sequence: 0`.
  """
  @spec genesis_state(module(), map(), integer(), String.t()) ::
          {:ok, State.t()} | {:error, Error.t()}
  def genesis_state(scenario, config, seed, simulation_id)
      when is_atom(scenario) and is_map(config) and is_integer(seed) and is_binary(simulation_id) do
    rng = RNG.seed(seed)

    case scenario.initial_state(config, rng) do
      {:ok, %State{} = state} ->
        {:ok, %State{state | simulation_id: simulation_id, sequence: 0}}

      {:error, reason} ->
        {:error,
         Error.new(:scenario_error, "scenario failed to build initial state", %{
           reason: inspect(reason)
         })}

      other ->
        {:error,
         Error.new(:scenario_error, "scenario initial_state/2 returned an invalid value", %{
           returned: inspect(other)
         })}
    end
  end

  @doc """
  Apply an ordered list of events to an initial state.

  Returns the reconstructed state or the first application error.
  """
  @spec from_events(State.t(), [Event.t()], module()) ::
          {:ok, State.t()} | {:error, Error.t()}
  def from_events(%State{} = initial_state, events, scenario) when is_list(events) do
    Reducer.apply_many(initial_state, events, scenario)
  end
end
