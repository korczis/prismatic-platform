defmodule Prismatic.Simulation.Instance do
  @moduledoc """
  A live, in-memory handle to a running simulation.

  An instance bundles the simulation metadata, the current authoritative state,
  and the bound event/snapshot store adapters (`{module, handle}` pairs). It is a
  plain value threaded by the caller — there is no global process — so instances
  are trivially isolated across tests and concurrent simulations.
  """

  alias Prismatic.Simulation.Simulation
  alias Prismatic.Simulation.State

  @type store :: {module(), term()}

  @type t :: %__MODULE__{
          simulation: Simulation.t(),
          state: State.t(),
          event_store: store(),
          snapshot_store: store(),
          snapshot_every: pos_integer() | nil
        }

  @enforce_keys [:simulation, :state, :event_store, :snapshot_store]
  defstruct simulation: nil,
            state: nil,
            event_store: nil,
            snapshot_store: nil,
            snapshot_every: nil
end
