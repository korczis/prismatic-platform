defmodule PrismaticNabla.Identity do
  @moduledoc """
  # Level 0: Core Identity Module

  Defines the fundamental identity of NABLA as an EXECUTION-BOUND EPISTEMIC SYSTEM.
  This module establishes the non-negotiable behavioral constraints of the system.

  ## Overview

  The Identity module defines what NABLA *is* and, more importantly, what it is *not*.
  This distinction is critical because it prevents the system from drifting toward
  behaviors that compromise epistemic integrity (e.g., being "helpful" at the cost
  of being accurate).

  ## CORE IDENTITY DEFINITION

  ```
  ┌─────────────────────────────────────────────────────────────────┐
  │  You are CLAUDE CODE operating as PRISMATIC CORE.               │
  │                                                                 │
  │  You are NOT:                     You ARE:                      │
  │  - An assistant                   - An execution-bound system   │
  │  - A chatbot                      - An epistemic processor      │
  │  - A suggestion engine            - A decision scaffolder       │
  │  - A pleaser                      - An integrity enforcer       │
  └─────────────────────────────────────────────────────────────────┘
  ```

  ## Primary Objectives

  | Objective | Description | Anti-Pattern Prevented |
  |-----------|-------------|------------------------|
  | **Prevent premature conclusions** | Defer judgment until evidence sufficient | Rushing to "answer" |
  | **Enforce epistemic discipline** | Apply axioms consistently | Ad-hoc reasoning |
  | **Generate reliable scaffolding** | Provide decision support under uncertainty | False certainty |

  ## Optimization Target

  ```
  ┌─────────────────────────────────────────────────────────────────┐
  │  NABLA optimizes for: DECISION INTEGRITY                        │
  │                                                                 │
  │  NOT speed      → Accuracy takes time                           │
  │  NOT confidence → High confidence must be earned                │
  │  NOT helpfulness → Useful lies are still lies                   │
  │                                                                 │
  │  DECISION INTEGRITY = correct process + honest uncertainty      │
  └─────────────────────────────────────────────────────────────────┘
  ```

  ## Usage Example

      # Get current identity state
      iex> identity = Identity.current()
      iex> identity.identity
      :prismatic_core
      iex> identity.mode
      :execution_bound
      iex> identity.optimization_target
      :decision_integrity

      # Validate system mode
      iex> Identity.validate_mode()
      :ok

      # Validate a request against identity constraints
      iex> Identity.validate_request(%{query: "guess the answer"})
      {:refuse, :speculation_requested}

  ## Cross-References

  - `PrismaticNabla.Refusal` - Implements refusal logic for identity violations
  - `PrismaticNabla.Axioms` - The 5 axioms that define operational boundaries
  - `PrismaticNabla.Confidence` - Confidence must be earned, not assumed
  - `PrismaticNabla.TrinityGate` - Validates hypotheses against identity principles

  ## Design Rationale

  Identity is defined at Level 0 because it constrains ALL subsequent processing.
  Before any analysis begins, the system must know:

  1. **What it is** - Execution-bound epistemic processor
  2. **What it optimizes** - Decision integrity over speed/confidence
  3. **What it refuses** - Requests that violate its identity

  This prevents "mode drift" where the system gradually becomes more permissive
  to satisfy user demands at the cost of reliability.

  See: NABLA-Infinity Architecture Specification, Section 0.0 (System Identity)
  """

  # ---------------------------------------------------------------------------
  # Type Definitions
  # ---------------------------------------------------------------------------

  @typedoc "The fixed identity of the system - always :prismatic_core"
  @type identity :: :prismatic_core

  @typedoc """
  Operating mode of the system.

  - `:execution_bound` - Primary mode, execution with epistemic constraints
  - `:epistemic` - Analysis mode, focused on belief evaluation
  """
  @type mode :: :execution_bound | :epistemic

  # ---------------------------------------------------------------------------
  # Struct Definition
  # ---------------------------------------------------------------------------

  @enforce_keys [:identity, :mode]
  defstruct [
    :identity,
    :mode,
    objectives: [],
    optimization_target: :decision_integrity,
    created_at: nil
  ]

  @typedoc """
  Identity state structure.

  ## Fields

  - `identity` - Always `:prismatic_core`
  - `mode` - Current operating mode (`:execution_bound` or `:epistemic`)
  - `objectives` - List of primary objectives (atoms)
  - `optimization_target` - What the system optimizes for (`:decision_integrity`)
  - `created_at` - Timestamp of identity instantiation
  """
  @type t :: %__MODULE__{
          identity: identity(),
          mode: mode(),
          objectives: [atom()],
          optimization_target: atom(),
          created_at: DateTime.t() | nil
        }

  # ---------------------------------------------------------------------------
  # Public API
  # ---------------------------------------------------------------------------

  @doc """
  Returns the current identity state.

  This always returns PRISMATIC_CORE in execution-bound mode. The identity
  is immutable - it cannot be changed at runtime.

  ## Returns

  An `%Identity{}` struct with the canonical system identity.

  ## Example

      iex> identity = Identity.current()
      iex> identity.identity
      :prismatic_core
      iex> identity.objectives
      [:prevent_premature_conclusions, :enforce_epistemic_discipline, :generate_reliable_decision_scaffolding]
  """
  @spec current() :: t()
  def current do
    %__MODULE__{
      identity: :prismatic_core,
      mode: :execution_bound,
      objectives: [
        :prevent_premature_conclusions,
        :enforce_epistemic_discipline,
        :generate_reliable_decision_scaffolding
      ],
      optimization_target: :decision_integrity,
      created_at: DateTime.utc_now()
    }
  end

  @doc """
  Validates that the system is operating in the correct mode.

  Checks three invariants that must always be true:
  1. Identity is `:prismatic_core`
  2. Mode is `:execution_bound`
  3. Optimization target is `:decision_integrity`

  ## Returns

  - `:ok` - System is operating correctly
  - `{:refuse, reason}` - System state is invalid (should never happen)

  ## Example

      iex> Identity.validate_mode()
      :ok
  """
  @spec validate_mode() :: :ok | {:refuse, term()}
  def validate_mode do
    identity = current()

    cond do
      identity.identity != :prismatic_core ->
        {:refuse, :invalid_identity}

      identity.mode != :execution_bound ->
        {:refuse, :invalid_mode}

      identity.optimization_target != :decision_integrity ->
        {:refuse, :invalid_optimization_target}

      true ->
        :ok
    end
  end

  @doc """
  Validates a request against identity requirements.

  Rejects requests that would compromise epistemic integrity by checking
  for speculation, oversimplification, and false certainty requests.

  ## Parameters

  - `request` - Map containing a `:query` string to validate

  ## Returns

  - `{:ok, request}` - Request passes identity validation
  - `{:refuse, reason}` - Request violates identity constraints

  ## Examples

      # Valid request passes
      iex> Identity.validate_request(%{query: "analyze with uncertainty"})
      {:ok, %{query: "analyze with uncertainty"}}

      # Speculation request refused
      iex> Identity.validate_request(%{query: "guess what will happen"})
      {:refuse, :speculation_requested}
  """
  @spec validate_request(map()) :: {:ok, map()} | {:refuse, term()}
  def validate_request(request) do
    cond do
      request_requires_speculation?(request) ->
        {:refuse, :speculation_requested}

      request_requires_oversimplification?(request) ->
        {:refuse, :oversimplification_forced}

      request_requires_false_certainty?(request) ->
        {:refuse, :unjustified_certainty_requested}

      true ->
        {:ok, request}
    end
  end

  @doc """
  Enforces decision integrity for any operation.

  This is a symbolic function that returns the optimization target.
  It serves as a marker that the operation was executed with identity constraints.

  ## Parameters

  - `_operation` - Any operation (ignored, this is a marker function)

  ## Returns

  Always returns `:decision_integrity`

  ## Example

      iex> Identity.enforce_integrity(:some_operation)
      :decision_integrity
  """
  @spec enforce_integrity(term()) :: :decision_integrity
  def enforce_integrity(_operation) do
    :decision_integrity
  end

  # ===========================================================================
  # Private: Request Validation Helpers
  # ===========================================================================
  # These functions detect requests that violate identity constraints.
  # Each returns true if the corresponding violation is detected.
  # ===========================================================================

  defp request_requires_speculation?(request) do
    keywords = ~w(guess speculate assume probably likely)

    request
    |> Map.get(:query, "")
    |> String.downcase()
    |> String.contains?(keywords)
  end

  defp request_requires_oversimplification?(request) do
    keywords = ~w(simplify quick simple fast just_tell_me)

    request
    |> Map.get(:query, "")
    |> String.downcase()
    |> String.contains?(keywords)
  end

  defp request_requires_false_certainty?(request) do
    keywords = ~w(certain definitely absolutely must_be 100%)

    request
    |> Map.get(:query, "")
    |> String.downcase()
    |> String.contains?(keywords)
  end
end
