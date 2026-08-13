defmodule Prismatic.Simulation.SnapshotStore.InMemory do
  @moduledoc """
  ETS-backed in-memory `Prismatic.Simulation.SnapshotStore` adapter for tests.

  Each `new/0` allocates a fresh, private table (no process-global state). Keys
  are `{sim_id, sequence}` → `%Snapshot{}`.
  """

  @behaviour Prismatic.Simulation.SnapshotStore

  alias Prismatic.Simulation.Snapshot

  @type t :: %__MODULE__{tid: :ets.tid()}
  defstruct [:tid]

  @doc "Allocate a fresh, isolated in-memory snapshot store."
  @spec new() :: {:ok, t()}
  def new do
    tid = :ets.new(:simulation_snapshots, [:set, :public])
    {:ok, %__MODULE__{tid: tid}}
  end

  @impl true
  def save(%__MODULE__{tid: tid}, %Snapshot{} = snapshot) do
    :ets.insert(tid, {{snapshot.simulation_id, snapshot.sequence}, snapshot})
    {:ok, snapshot}
  end

  @impl true
  def load_latest(%__MODULE__{} = store, sim_id) do
    load_at_or_before(store, sim_id, :infinity)
  end

  @impl true
  def load_at_or_before(%__MODULE__{tid: tid}, sim_id, sequence) do
    guard =
      case sequence do
        :infinity -> []
        seq -> [{:"=<", :"$1", seq}]
      end

    match = [{{{sim_id, :"$1"}, :"$2"}, guard, [:"$2"]}]

    snapshot =
      tid
      |> :ets.select(match)
      |> Enum.sort_by(& &1.sequence, :desc)
      |> List.first()

    {:ok, snapshot}
  end

  @impl true
  def delete_all(%__MODULE__{tid: tid}, sim_id) do
    :ets.match_delete(tid, {{sim_id, :_}, :_})
    :ok
  end
end
