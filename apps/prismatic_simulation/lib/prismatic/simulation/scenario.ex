defmodule Prismatic.Simulation.Scenario do
  @moduledoc """
  Behaviour implemented by scenario modules to supply domain-specific behaviour
  to the otherwise domain-neutral kernel.

  The kernel drives every command through a fixed pipeline and calls back into
  the scenario at explicit points:

      validate_command → authorize_command → decide → (kernel sequences events)
      → apply_event (per event) → validate_state

  ### Separation of concerns

    * `validate_command/2` — structural / domain validity of the intent.
    * `authorize_command/2` — permission check (optional; defaults to `:ok`).
    * `decide/3` — the deterministic decision. Receives the current RNG state,
      returns **event descriptions** (plain maps) plus the advanced RNG state.
      It must be a pure function of `(state, command, rng)`.
    * `apply_event/2` — fold a single event into new state. Must be deterministic
      and must not perform I/O.
    * `validate_state/1` — invariant check on the resulting state (optional;
      defaults to `:ok`).

  ### Event descriptions

  `decide/3` returns a list of maps, each describing an event to emit. Supported
  keys: `:type` (required), `:payload`, `:logical_time`, `:actor_id`,
  `:metadata`. The kernel assigns `id`, `sequence`, `command_id`, `rng_state`
  and `schema_version`; the scenario must not set them.
  """

  alias Prismatic.Simulation.Command
  alias Prismatic.Simulation.Event
  alias Prismatic.Simulation.RNG
  alias Prismatic.Simulation.State

  @typedoc "A plain-map description of an event to be emitted (see moduledoc)."
  @type event_data :: map()

  @callback initial_state(config :: map(), rng_state :: RNG.State.t()) ::
              {:ok, State.t()} | {:error, term()}

  @callback validate_command(State.t(), Command.t()) :: :ok | {:error, term()}

  @callback authorize_command(State.t(), Command.t()) :: :ok | {:error, term()}

  @callback decide(State.t(), Command.t(), RNG.State.t()) ::
              {:ok, [event_data()], RNG.State.t()} | {:error, term()}

  @callback apply_event(State.t(), Event.t()) :: {:ok, State.t()} | {:error, term()}

  @callback validate_state(State.t()) :: :ok | {:error, term()}

  @optional_callbacks authorize_command: 2, validate_state: 1
end
