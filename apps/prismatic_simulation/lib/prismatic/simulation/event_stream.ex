defmodule Prismatic.Simulation.EventStream do
  @moduledoc """
  Behaviour for the canonical, append-only event stream of a simulation.

  Adapters (in-memory for tests, Ecto for production in a later prompt) must
  guarantee:

    * **atomic append** — a batch of events for one command is committed all or
      nothing,
    * **optimistic concurrency** — `append/4` rejects a mismatched
      `expected_sequence` with a `:stale_sequence` error,
    * **idempotency** — a previously-committed `command_id` is rejected with a
      `:duplicate_command` error and emits no new events,
    * **contiguity** — appended sequences must be `expected_sequence + 1 …` with
      no gaps.

  The `store` argument is an opaque adapter handle. All adapters must pass the
  shared contract tests in `Prismatic.Simulation.EventStreamContract`.
  """

  alias Prismatic.Simulation.Error
  alias Prismatic.Simulation.Event

  @type store :: term()
  @type simulation_id :: String.t()

  @callback append(store(), simulation_id(), non_neg_integer(), [Event.t()]) ::
              {:ok, [Event.t()]} | {:error, Error.t()}

  @callback load(store(), simulation_id(), non_neg_integer()) ::
              {:ok, [Event.t()]} | {:error, Error.t()}

  @callback latest_sequence(store(), simulation_id()) :: {:ok, non_neg_integer()}

  @callback command_seen?(store(), simulation_id(), String.t()) :: boolean()
end
