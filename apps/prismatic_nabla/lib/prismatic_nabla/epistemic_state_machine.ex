defmodule PrismaticNabla.EpistemicStateMachine do
  @moduledoc """
  # Epistemic State Machine for NABLA

  Implements a formal state machine for tracking belief status transitions
  within the NABLA-Infinity epistemic framework. Enforces valid state
  transitions and preserves complete transition history.

  ## Overview

  The Epistemic State Machine (ESM) provides rigorous state management for
  beliefs as they progress through the epistemic lifecycle. It ensures that
  beliefs cannot jump states arbitrarily and maintains an auditable history
  of all transitions.

  ## State Diagram

  ```
  ┌─────────────────────────────────────────────────────────────────────────┐
  │                    EPISTEMIC STATE MACHINE                               │
  │                                                                         │
  │     ┌──────────┐    hypothesize    ┌──────────────┐                     │
  │     │ :unknown ├──────────────────►│ :hypothesized │                    │
  │     └──────────┘                   └───────┬───────┘                    │
  │                                            │                            │
  │                              ┌─────────────┼─────────────┐              │
  │                              │ support     │ refute      │              │
  │                              ▼             │             ▼              │
  │                     ┌────────────┐         │      ┌──────────┐          │
  │                     │ :supported │         │      │ :refuted │          │
  │                     └─────┬──────┘         │      └────┬─────┘          │
  │                           │                │           │                │
  │                           │ validate       │           │ expire         │
  │                           ▼                │           ▼                │
  │                    ┌────────────┐          │     ┌──────────┐           │
  │                    │ :validated │          │     │ :expired │           │
  │                    └─────┬──────┘          │     └──────────┘           │
  │                          │                 │                            │
  │                          │ expire          │ expire (time decay)        │
  │                          ▼                 ▼                            │
  │                    ┌──────────────────────────┐                         │
  │                    │        :expired          │                         │
  │                    │   (terminal state)       │                         │
  │                    └──────────────────────────┘                         │
  │                                                                         │
  └─────────────────────────────────────────────────────────────────────────┘
  ```

  ## Valid States

  | State | Description | Entry Conditions |
  |-------|-------------|------------------|
  | `:unknown` | Initial state, no hypothesis formed | Default state on creation |
  | `:hypothesized` | Hypothesis created but not validated | From `:unknown` via hypothesize |
  | `:supported` | Evidence supports but not Trinity validated | From `:hypothesized` via support |
  | `:validated` | Passed Trinity Gate validation | From `:supported` via validate |
  | `:refuted` | Evidence contradicts hypothesis | From `:hypothesized` via refute |
  | `:expired` | Time decay reduced confidence below threshold | From any non-terminal state |

  ## Valid Transitions

  | From | To | Trigger | Guard |
  |------|----|---------|-------|
  | `:unknown` | `:hypothesized` | `:hypothesize` | Must have subject |
  | `:hypothesized` | `:supported` | `:support` | Must have supporting evidence |
  | `:hypothesized` | `:refuted` | `:refute` | Must have contradicting evidence |
  | `:supported` | `:validated` | `:validate` | Must pass Trinity Gate |
  | `*` (any) | `:expired` | `:expire` | Confidence below threshold |

  ## Transition Guards

  Guards are optional predicates that must return `true` for a transition to proceed.
  They enable conditional state transitions based on external factors.

  ## Usage Example

      # Create new state machine
      iex> {:ok, esm} = EpistemicStateMachine.new()
      iex> esm.current_state
      :unknown

      # Check if transition is valid
      iex> EpistemicStateMachine.can_transition?(esm, :hypothesize)
      true

      # Perform transition
      iex> {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)
      iex> esm.current_state
      :hypothesized

      # Invalid transition is rejected
      iex> EpistemicStateMachine.transition(esm, :validate)
      {:error, {:invalid_transition, :hypothesized, :validate}}

      # View history
      iex> EpistemicStateMachine.history(esm)
      [%{from: :unknown, to: :hypothesized, trigger: :hypothesize, ...}]

  ## Cross-References

  - `PrismaticNabla.Hypothesis` - Hypothesis structure that uses this state machine
  - `PrismaticNabla.TrinityGate` - Validation layer for `:supported` -> `:validated`
  - `PrismaticNabla.Confidence` - Confidence scoring affects `:expire` transitions
  - `PrismaticNabla.Types.EpistemicState` - Overall epistemic state container

  ## Design Rationale

  The state machine prevents epistemic shortcuts that would compromise belief
  integrity. For example, a hypothesis cannot jump directly from `:unknown` to
  `:validated` - it must accumulate evidence through intermediate states.

  This mirrors the scientific method:
  1. Form hypothesis (`:unknown` -> `:hypothesized`)
  2. Gather supporting evidence (`:hypothesized` -> `:supported`)
  3. Validate through peer review (`:supported` -> `:validated`)

  See: NABLA-Infinity Architecture Specification, Section 3.1 (State Management)
  """

  # ---------------------------------------------------------------------------
  # Module Constants
  # ---------------------------------------------------------------------------

  @valid_states [:unknown, :hypothesized, :supported, :validated, :refuted, :expired]

  @terminal_states [:expired]

  @transitions %{
    unknown: [:hypothesize],
    hypothesized: [:support, :refute, :expire],
    supported: [:validate, :expire],
    validated: [:expire],
    refuted: [:expire],
    expired: []
  }

  @transition_targets %{
    hypothesize: :hypothesized,
    support: :supported,
    refute: :refuted,
    validate: :validated,
    expire: :expired
  }

  # ---------------------------------------------------------------------------
  # Type Definitions
  # ---------------------------------------------------------------------------

  @typedoc "Valid epistemic states"
  @type state :: :unknown | :hypothesized | :supported | :validated | :refuted | :expired

  @typedoc "Valid transition triggers"
  @type trigger :: :hypothesize | :support | :refute | :validate | :expire

  @typedoc "Guard function that must return true for transition to proceed"
  @type guard :: (t() -> boolean()) | nil

  @typedoc """
  A transition record in the history.

  ## Fields

  - `from` - State before transition
  - `to` - State after transition
  - `trigger` - What triggered the transition
  - `timestamp` - When the transition occurred
  - `metadata` - Additional context about the transition
  """
  @type transition_record :: %{
          from: state(),
          to: state(),
          trigger: trigger(),
          timestamp: DateTime.t(),
          metadata: map()
        }

  @typedoc """
  The Epistemic State Machine structure.

  ## Fields

  - `id` - Unique identifier for this state machine
  - `current_state` - The current epistemic state
  - `history` - Complete list of state transitions (newest first)
  - `guards` - Map of trigger atoms to guard functions
  - `created_at` - When the state machine was created
  - `updated_at` - When the state machine was last updated
  - `metadata` - Additional context about the state machine
  """
  @type t :: %__MODULE__{
          id: String.t(),
          current_state: state(),
          history: [transition_record()],
          guards: %{trigger() => guard()},
          created_at: DateTime.t(),
          updated_at: DateTime.t() | nil,
          metadata: map()
        }

  # ---------------------------------------------------------------------------
  # Struct Definition
  # ---------------------------------------------------------------------------

  @enforce_keys [:id, :current_state, :created_at]
  defstruct [
    :id,
    :current_state,
    :created_at,
    :updated_at,
    history: [],
    guards: %{},
    metadata: %{}
  ]

  # ---------------------------------------------------------------------------
  # Public API
  # ---------------------------------------------------------------------------

  @doc """
  Creates a new Epistemic State Machine in the `:unknown` state.

  ## Options

  - `:id` - Custom identifier (auto-generated if not provided)
  - `:guards` - Map of trigger atoms to guard functions
  - `:metadata` - Additional context to store with the state machine

  ## Returns

  - `{:ok, %EpistemicStateMachine{}}` - Successfully created state machine

  ## Examples

      # Create with defaults
      iex> {:ok, esm} = EpistemicStateMachine.new()
      iex> esm.current_state
      :unknown

      # Create with custom ID
      iex> {:ok, esm} = EpistemicStateMachine.new(id: "esm-custom-123")
      iex> esm.id
      "esm-custom-123"

      # Create with guards
      iex> guard = fn esm -> Map.get(esm.metadata, :has_evidence, false) end
      iex> {:ok, esm} = EpistemicStateMachine.new(guards: %{support: guard})
  """
  @spec new(keyword()) :: {:ok, t()}
  def new(opts \\ []) do
    now = DateTime.utc_now()

    esm = %__MODULE__{
      id: Keyword.get_lazy(opts, :id, &generate_id/0),
      current_state: :unknown,
      history: [],
      guards: Keyword.get(opts, :guards, %{}),
      created_at: now,
      updated_at: nil,
      metadata: Keyword.get(opts, :metadata, %{})
    }

    {:ok, esm}
  end

  @doc """
  Attempts to transition the state machine to a new state.

  The transition will only succeed if:
  1. The trigger is valid for the current state
  2. All guards for the trigger return `true`

  ## Parameters

  - `esm` - The state machine to transition
  - `trigger` - The trigger to apply (`:hypothesize`, `:support`, etc.)
  - `opts` - Optional keyword list:
    - `:metadata` - Additional context to record with the transition

  ## Returns

  - `{:ok, %EpistemicStateMachine{}}` - Transition succeeded
  - `{:error, {:invalid_transition, current_state, trigger}}` - Invalid trigger for current state
  - `{:error, {:guard_failed, trigger}}` - Guard function returned false
  - `{:error, :terminal_state}` - Cannot transition from terminal state

  ## Examples

      # Valid transition
      iex> {:ok, esm} = EpistemicStateMachine.new()
      iex> {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)
      iex> esm.current_state
      :hypothesized

      # Invalid transition (skipping states)
      iex> {:ok, esm} = EpistemicStateMachine.new()
      iex> EpistemicStateMachine.transition(esm, :validate)
      {:error, {:invalid_transition, :unknown, :validate}}

      # With metadata
      iex> {:ok, esm} = EpistemicStateMachine.new()
      iex> {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize, metadata: %{reason: "observed pattern"})
      iex> hd(esm.history).metadata
      %{reason: "observed pattern"}
  """
  @spec transition(t(), trigger(), keyword()) ::
          {:ok, t()} | {:error, term()}
  def transition(esm, trigger, opts \\ []) do
    with :ok <- validate_not_terminal(esm),
         :ok <- validate_transition(esm, trigger),
         :ok <- evaluate_guards(esm, trigger) do
      now = DateTime.utc_now()
      target_state = Map.fetch!(@transition_targets, trigger)

      transition_record = %{
        from: esm.current_state,
        to: target_state,
        trigger: trigger,
        timestamp: now,
        metadata: Keyword.get(opts, :metadata, %{})
      }

      updated_esm = %{
        esm
        | current_state: target_state,
          history: [transition_record | esm.history],
          updated_at: now
      }

      {:ok, updated_esm}
    end
  end

  @doc """
  Returns the current state of the state machine.

  ## Parameters

  - `esm` - The state machine to query

  ## Returns

  The current state atom (`:unknown`, `:hypothesized`, etc.)

  ## Examples

      iex> {:ok, esm} = EpistemicStateMachine.new()
      iex> EpistemicStateMachine.current_state(esm)
      :unknown
  """
  @spec current_state(t()) :: state()
  def current_state(%__MODULE__{current_state: state}), do: state

  @doc """
  Checks if a transition is valid from the current state.

  This only checks if the transition is structurally valid (allowed by the
  state machine definition). It does NOT evaluate guards.

  ## Parameters

  - `esm` - The state machine to check
  - `trigger` - The trigger to check

  ## Returns

  - `true` - Transition is valid
  - `false` - Transition is invalid or state is terminal

  ## Examples

      iex> {:ok, esm} = EpistemicStateMachine.new()
      iex> EpistemicStateMachine.can_transition?(esm, :hypothesize)
      true

      iex> EpistemicStateMachine.can_transition?(esm, :validate)
      false
  """
  @spec can_transition?(t(), trigger()) :: boolean()
  def can_transition?(%__MODULE__{current_state: state}, trigger) do
    valid_triggers = Map.get(@transitions, state, [])
    trigger in valid_triggers
  end

  @doc """
  Returns the complete transition history of the state machine.

  History is ordered with newest transitions first.

  ## Parameters

  - `esm` - The state machine to query

  ## Returns

  List of transition records, newest first.

  ## Examples

      iex> {:ok, esm} = EpistemicStateMachine.new()
      iex> {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)
      iex> {:ok, esm} = EpistemicStateMachine.transition(esm, :support)
      iex> history = EpistemicStateMachine.history(esm)
      iex> length(history)
      2
      iex> hd(history).trigger
      :support
  """
  @spec history(t()) :: [transition_record()]
  def history(%__MODULE__{history: history}), do: history

  @doc """
  Returns all valid states in the state machine.

  ## Returns

  List of valid state atoms.

  ## Examples

      iex> EpistemicStateMachine.valid_states()
      [:unknown, :hypothesized, :supported, :validated, :refuted, :expired]
  """
  @spec valid_states() :: [state()]
  def valid_states, do: @valid_states

  @doc """
  Returns all terminal states (states with no outgoing transitions).

  ## Returns

  List of terminal state atoms.

  ## Examples

      iex> EpistemicStateMachine.terminal_states()
      [:expired]
  """
  @spec terminal_states() :: [state()]
  def terminal_states, do: @terminal_states

  @doc """
  Checks if the state machine is in a terminal state.

  ## Parameters

  - `esm` - The state machine to check

  ## Returns

  - `true` - State machine is in a terminal state
  - `false` - State machine can still transition

  ## Examples

      iex> {:ok, esm} = EpistemicStateMachine.new()
      iex> EpistemicStateMachine.terminal?(esm)
      false

      iex> {:ok, esm} = EpistemicStateMachine.new()
      iex> {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)
      iex> {:ok, esm} = EpistemicStateMachine.transition(esm, :expire)
      iex> EpistemicStateMachine.terminal?(esm)
      true
  """
  @spec terminal?(t()) :: boolean()
  def terminal?(%__MODULE__{current_state: state}) do
    state in @terminal_states
  end

  @doc """
  Returns valid triggers for the current state.

  ## Parameters

  - `esm` - The state machine to query

  ## Returns

  List of trigger atoms that can be applied from the current state.

  ## Examples

      iex> {:ok, esm} = EpistemicStateMachine.new()
      iex> EpistemicStateMachine.valid_triggers(esm)
      [:hypothesize]

      iex> {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)
      iex> EpistemicStateMachine.valid_triggers(esm)
      [:support, :refute, :expire]
  """
  @spec valid_triggers(t()) :: [trigger()]
  def valid_triggers(%__MODULE__{current_state: state}) do
    Map.get(@transitions, state, [])
  end

  @doc """
  Adds or updates a guard for a specific trigger.

  Guards are functions that receive the state machine and return a boolean.
  If a guard returns `false`, the corresponding transition is blocked.

  ## Parameters

  - `esm` - The state machine to update
  - `trigger` - The trigger to guard
  - `guard_fn` - Function of type `(t() -> boolean())`

  ## Returns

  Updated state machine with the guard installed.

  ## Examples

      iex> {:ok, esm} = EpistemicStateMachine.new()
      iex> guard = fn esm -> Map.get(esm.metadata, :has_evidence, false) end
      iex> esm = EpistemicStateMachine.set_guard(esm, :support, guard)
      iex> {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)
      iex> EpistemicStateMachine.transition(esm, :support)
      {:error, {:guard_failed, :support}}
  """
  @spec set_guard(t(), trigger(), guard()) :: t()
  def set_guard(esm, trigger, guard_fn) do
    updated_guards = Map.put(esm.guards, trigger, guard_fn)
    %{esm | guards: updated_guards}
  end

  @doc """
  Removes a guard for a specific trigger.

  ## Parameters

  - `esm` - The state machine to update
  - `trigger` - The trigger to unguard

  ## Returns

  Updated state machine with the guard removed.

  ## Examples

      iex> {:ok, esm} = EpistemicStateMachine.new()
      iex> guard = fn _ -> false end
      iex> esm = EpistemicStateMachine.set_guard(esm, :hypothesize, guard)
      iex> esm = EpistemicStateMachine.remove_guard(esm, :hypothesize)
      iex> {:ok, _} = EpistemicStateMachine.transition(esm, :hypothesize)
  """
  @spec remove_guard(t(), trigger()) :: t()
  def remove_guard(esm, trigger) do
    updated_guards = Map.delete(esm.guards, trigger)
    %{esm | guards: updated_guards}
  end

  @doc """
  Updates the metadata of the state machine.

  ## Parameters

  - `esm` - The state machine to update
  - `metadata` - New metadata to merge (uses deep merge)

  ## Returns

  Updated state machine with merged metadata.

  ## Examples

      iex> {:ok, esm} = EpistemicStateMachine.new()
      iex> esm = EpistemicStateMachine.update_metadata(esm, %{has_evidence: true})
      iex> esm.metadata
      %{has_evidence: true}
  """
  @spec update_metadata(t(), map()) :: t()
  def update_metadata(esm, metadata) do
    updated_metadata = Map.merge(esm.metadata, metadata)
    %{esm | metadata: updated_metadata, updated_at: DateTime.utc_now()}
  end

  @doc """
  Gets the time spent in the current state.

  ## Parameters

  - `esm` - The state machine to query

  ## Returns

  Duration in seconds since the last transition (or creation if no transitions).

  ## Examples

      iex> {:ok, esm} = EpistemicStateMachine.new()
      iex> Process.sleep(100)
      iex> EpistemicStateMachine.time_in_state(esm) >= 0
      true
  """
  @spec time_in_state(t()) :: non_neg_integer()
  def time_in_state(esm) do
    last_change =
      case esm.history do
        [latest | _] -> latest.timestamp
        [] -> esm.created_at
      end

    DateTime.diff(DateTime.utc_now(), last_change, :second)
  end

  @doc """
  Serializes the state machine to a map.

  ## Parameters

  - `esm` - The state machine to serialize

  ## Returns

  Map representation suitable for JSON encoding.

  ## Examples

      iex> {:ok, esm} = EpistemicStateMachine.new()
      iex> map = EpistemicStateMachine.to_map(esm)
      iex> map.current_state
      :unknown
  """
  @spec to_map(t()) :: map()
  def to_map(esm) do
    %{
      id: esm.id,
      current_state: esm.current_state,
      is_terminal: terminal?(esm),
      valid_triggers: valid_triggers(esm),
      transition_count: length(esm.history),
      time_in_state_seconds: time_in_state(esm),
      history:
        Enum.map(esm.history, fn record ->
          %{
            from: record.from,
            to: record.to,
            trigger: record.trigger,
            timestamp: DateTime.to_iso8601(record.timestamp),
            metadata: record.metadata
          }
        end),
      created_at: DateTime.to_iso8601(esm.created_at),
      updated_at: esm.updated_at && DateTime.to_iso8601(esm.updated_at),
      metadata: esm.metadata
    }
  end

  # ===========================================================================
  # Private: Validation Functions
  # ===========================================================================

  defp validate_not_terminal(%__MODULE__{current_state: state}) do
    if state in @terminal_states do
      {:error, :terminal_state}
    else
      :ok
    end
  end

  defp validate_transition(%__MODULE__{current_state: state}, trigger) do
    valid_triggers = Map.get(@transitions, state, [])

    if trigger in valid_triggers do
      :ok
    else
      {:error, {:invalid_transition, state, trigger}}
    end
  end

  defp evaluate_guards(esm, trigger) do
    case Map.get(esm.guards, trigger) do
      nil ->
        :ok

      guard_fn when is_function(guard_fn, 1) ->
        if guard_fn.(esm) do
          :ok
        else
          {:error, {:guard_failed, trigger}}
        end
    end
  end

  # ===========================================================================
  # Private: ID Generation
  # ===========================================================================

  defp generate_id do
    "esm-" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end
end
