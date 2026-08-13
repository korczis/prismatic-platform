defmodule Prismatic.Simulation.Branch do
  @moduledoc """
  Provenance metadata and pure helpers for simulation branching.

  A branch is a new, independently-evolving simulation forked from a historical
  sequence of a parent.

  ## Sequence policy (chosen and documented)

  The kernel uses a **continuation** policy rather than restarting the branch at
  sequence 1: the branch inherits the parent's event history `1..fork_sequence`
  (re-branded to the branch's identity) and continues numbering from
  `fork_sequence + 1`. This makes the branch **independently replayable** from
  its own `(scenario, config, seed)` genesis plus its own stream — with no
  reference to the parent and no dependency on any snapshot — and makes
  "branch state at creation == parent state at fork" hold **exactly** (identical
  sequence and state hash, only `simulation_id` differs).

  This is an explicit, documented choice among the equivalent policies the
  specification permits.

  ## RNG

  The branch inherits the parent's RNG continuation at the fork (provenance
  preserved). `branch_seed` participates in deriving the branch identity and is
  recorded for lineage; the kernel does not reseed at the fork, which is what
  preserves exact fork-point equality.
  """

  alias Prismatic.Simulation.Event
  alias Prismatic.Simulation.Ids

  @type t :: %__MODULE__{
          simulation_id: String.t(),
          parent_simulation_id: String.t(),
          forked_at_sequence: non_neg_integer(),
          branch_seed: integer(),
          label: String.t() | nil,
          metadata: map()
        }

  @enforce_keys [:simulation_id, :parent_simulation_id, :forked_at_sequence, :branch_seed]
  defstruct simulation_id: nil,
            parent_simulation_id: nil,
            forked_at_sequence: nil,
            branch_seed: nil,
            label: nil,
            metadata: %{}

  @doc """
  Re-brand a parent's events to a branch identity.

  Each event's `simulation_id` is set to `new_simulation_id` and its `id` is
  recomputed deterministically for the branch. Sequences, payloads, RNG states
  and command IDs are preserved so the branch reproduces the parent's history.
  """
  @spec rebrand_events([Event.t()], String.t()) :: [Event.t()]
  def rebrand_events(events, new_simulation_id) when is_list(events) do
    Enum.map(events, fn %Event{} = ev ->
      %Event{
        ev
        | simulation_id: new_simulation_id,
          id: Ids.event_id(new_simulation_id, ev.sequence)
      }
    end)
  end
end
