defmodule Prismatic.Simulation.SnapshotStore do
  @moduledoc """
  Behaviour for persisting derived `Prismatic.Simulation.Snapshot` artifacts.

  Snapshots are optional and rebuildable; a store must never be treated as
  authoritative history. Implementations must key snapshots by
  `{simulation_id, sequence}` and support looking up the latest snapshot and the
  latest snapshot at or before a given sequence (for bounded replay).
  """

  alias Prismatic.Simulation.Error
  alias Prismatic.Simulation.Snapshot

  @type store :: term()
  @type simulation_id :: String.t()

  @callback save(store(), Snapshot.t()) :: {:ok, Snapshot.t()} | {:error, Error.t()}

  @callback load_latest(store(), simulation_id()) :: {:ok, Snapshot.t() | nil}

  @callback load_at_or_before(store(), simulation_id(), non_neg_integer()) ::
              {:ok, Snapshot.t() | nil}

  @callback delete_all(store(), simulation_id()) :: :ok
end
