defmodule Prismatic.Simulation.Snapshot do
  @moduledoc """
  A derived, verifiable point-in-time capture of simulation state.

  Snapshots are a **replay optimization**, never authoritative history. They may
  be deleted and rebuilt from the event stream at any time. A snapshot records
  the state, its verified hash and the RNG continuation so that replay can resume
  from `sequence + 1`.
  """

  alias Prismatic.Simulation.Error
  alias Prismatic.Simulation.RNG
  alias Prismatic.Simulation.State
  alias Prismatic.Simulation.StateHash

  @schema_version 1

  @type t :: %__MODULE__{
          simulation_id: String.t(),
          sequence: non_neg_integer(),
          logical_time: non_neg_integer(),
          state: State.t(),
          state_hash: StateHash.t(),
          rng_state: RNG.State.t(),
          schema_version: pos_integer(),
          inserted_at: DateTime.t() | nil
        }

  @enforce_keys [:simulation_id, :sequence, :state, :state_hash, :rng_state]
  defstruct simulation_id: nil,
            sequence: nil,
            logical_time: 0,
            state: nil,
            state_hash: nil,
            rng_state: nil,
            schema_version: @schema_version,
            inserted_at: nil

  @doc "The snapshot schema version."
  @spec schema_version() :: pos_integer()
  def schema_version, do: @schema_version

  @doc """
  Build a snapshot from the current state, computing its hash.

  ## Examples

      iex> rng = Prismatic.Simulation.RNG.seed(1)
      iex> s = %{Prismatic.Simulation.State.new("sim", rng) | sequence: 3}
      iex> snap = Prismatic.Simulation.Snapshot.build(s)
      iex> snap.sequence
      3
  """
  @spec build(State.t()) :: t()
  def build(%State{} = state) do
    %__MODULE__{
      simulation_id: state.simulation_id,
      sequence: state.sequence,
      logical_time: state.logical_time,
      state: state,
      state_hash: StateHash.compute(state),
      rng_state: state.rng_state
    }
  end

  @doc """
  Verify a snapshot's integrity by recomputing the hash of its embedded state.

  Returns `:ok` or a `:snapshot_corrupt` error.
  """
  @spec verify(t()) :: :ok | {:error, Error.t()}
  def verify(%__MODULE__{} = snap) do
    recomputed = StateHash.compute(snap.state)

    cond do
      snap.sequence != snap.state.sequence ->
        {:error,
         Error.new(:snapshot_corrupt, "snapshot sequence does not match embedded state", %{
           snapshot_sequence: snap.sequence,
           state_sequence: snap.state.sequence
         })}

      not StateHash.equal?(recomputed, snap.state_hash) ->
        {:error,
         Error.new(:snapshot_corrupt, "snapshot state hash mismatch", %{
           sequence: snap.sequence
         })}

      true ->
        :ok
    end
  end
end
