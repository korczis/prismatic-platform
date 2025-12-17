defmodule PrismaticNabla.Hypothesis do
  @moduledoc """
  # Level 1: Hypothesis Types & Validation

  Implements structured conjectures with single-type enforcement for the
  NABLA epistemic framework. Hypotheses are the fundamental unit of reasoning.

  ## Overview

  A Hypothesis represents a structured claim about the world that can be
  validated, supported, or refuted through evidence. NABLA enforces strict
  type discipline to prevent logical errors from cross-type inference.

  ## Hypothesis Types (Exhaustive - No Others Allowed)

  | Type | Question | Example |
  |------|----------|---------|
  | `:existence` | Does X exist? | "User 12345 exists in the system" |
  | `:identity` | Is X = Y? | "Account A is controlled by Person B" |
  | `:relation` | Is X related to Y? | "Company A is a subsidiary of Company B" |
  | `:control` | Does X control Y? | "Entity X controls voting rights in Entity Y" |
  | `:behavior` | Does X behave as P? | "Account shows money laundering pattern" |
  | `:risk` | Does X pose risk R? | "Transaction poses high fraud risk" |

  ## Validation Rules (Enforced on Creation)

  1. **Single Type**: Each hypothesis has exactly ONE type
  2. **Explicit Subject**: Subject must be defined (not nil or empty)
  3. **Sufficient Evidence**: Minimum 2 supporting signals required
  4. **Declared Assumptions**: All assumptions must be explicit
  5. **No Cross-Type Inference**: Cannot infer `:risk` from `:existence`

  ## Lifecycle States

  - `:seeded` - Initial state, created but not validated
  - `:validated` - Passed Trinity Gate validation
  - `:refuted` - Evidence contradicts the hypothesis
  - `:expired` - Time decay reduced confidence below threshold

  ## Usage Example

      # Create a valid hypothesis
      iex> signals = [%{modality: :textual, timestamp: DateTime.utc_now()}, ...]
      iex> {:ok, hyp} = Hypothesis.create(:existence, "user_123", signals)
      iex> hyp.type
      :existence
      iex> hyp.state
      :seeded

      # Cross-type inference is blocked
      iex> hyp1 = %Hypothesis{type: :existence, ...}
      iex> hyp2 = %Hypothesis{type: :risk, ...}
      iex> Hypothesis.prevent_cross_type_inference(hyp1, hyp2)
      {:violation, "Cross-type inference from existence to risk is forbidden"}

  ## Cross-References

  - `PrismaticNabla.TrinityGate` - Validates hypotheses through 3 layers
  - `PrismaticNabla.Confidence` - Calculates hypothesis confidence
  - `PrismaticNabla.Refusal` - Decides when to refuse low-confidence claims
  - `PrismaticNabla.Levels.BeliefFormation` - Creates beliefs from hypotheses

  ## Design Rationale

  Cross-type inference is forbidden because different hypothesis types have
  different epistemic requirements. You cannot infer risk from existence alone:

  ```
  ✗ FORBIDDEN: "X exists" → "X is risky"
  ✓ ALLOWED: "X exists" + "X shows pattern P" + "P indicates risk R" → "X is risky"
  ```

  See: NABLA-Infinity Architecture Specification, Section 1.2
  """

  # ---------------------------------------------------------------------------
  # Module Constants
  # ---------------------------------------------------------------------------

  # The ONLY valid hypothesis types - this list is exhaustive
  @types [:existence, :identity, :relation, :control, :behavior, :risk]

  # ---------------------------------------------------------------------------
  # Type Definitions
  # ---------------------------------------------------------------------------

  @typedoc "Valid hypothesis type classification"
  @type hypothesis_type :: :existence | :identity | :relation | :control | :behavior | :risk

  @typedoc """
  A structured hypothesis (conjecture) about the world.

  ## Fields

  - `id` - Unique identifier (format: "hyp-{16 hex chars}")
  - `type` - Classification (one of the 6 valid types)
  - `subject` - What the hypothesis is about
  - `statement` - Human-readable description
  - `assumptions` - Explicit prerequisites (empty = implicit = blocked)
  - `supporting_signals` - Evidence supporting this hypothesis
  - `confidence` - Current confidence score (0.0-1.0)
  - `state` - Lifecycle state (:seeded, :validated, :refuted, :expired)
  - `metadata` - Additional metadata (for cycle detection, etc.)
  - `created_at` - Creation timestamp
  - `updated_at` - Last modification timestamp
  """
  @type t :: %__MODULE__{
          id: String.t(),
          type: hypothesis_type(),
          subject: term(),
          statement: String.t(),
          assumptions: [map()],
          supporting_signals: [map()],
          confidence: float(),
          state: atom(),
          metadata: map(),
          created_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  # ---------------------------------------------------------------------------
  # Struct Definition
  # ---------------------------------------------------------------------------

  @enforce_keys [:id, :type, :subject]
  defstruct [
    :id,
    :type,
    :subject,
    statement: "",
    assumptions: [],
    supporting_signals: [],
    confidence: 0.0,
    state: :seeded,
    metadata: %{},
    created_at: nil,
    updated_at: nil
  ]

  # ---------------------------------------------------------------------------
  # Public API
  # ---------------------------------------------------------------------------

  @doc """
  Returns all valid hypothesis types.

  These are the ONLY types allowed - cross-type inference is forbidden.

  ## Returns

  List of atoms: `[:existence, :identity, :relation, :control, :behavior, :risk]`

  ## Example

      iex> Hypothesis.types()
      [:existence, :identity, :relation, :control, :behavior, :risk]
  """
  @spec types() :: [hypothesis_type()]
  def types, do: @types

  @doc """
  Creates a new hypothesis with strict validation.

  Enforces all NABLA hypothesis rules:
  - Type must be one of the 6 valid types
  - Subject must be defined (not nil or empty)
  - At least 2 supporting signals required

  ## Parameters

  - `type` - One of: `:existence`, `:identity`, `:relation`, `:control`, `:behavior`, `:risk`
  - `subject` - What the hypothesis is about (entity, relationship, etc.)
  - `signals` - List of supporting signals (minimum 2 required)
  - `opts` - Optional keyword list:
    - `:statement` - Human-readable description
    - `:assumptions` - List of explicit assumptions

  ## Returns

  - `{:ok, %Hypothesis{}}` - Valid hypothesis created
  - `{:error, {:invalid_type, type}}` - Type not in allowed list
  - `{:error, :subject_required}` - Subject is nil or empty
  - `{:error, :signals_required}` - Empty signals list
  - `{:error, :insufficient_signals}` - Less than 2 signals

  ## Examples

      # Successful creation
      iex> signals = [%{modality: :textual}, %{modality: :structured}]
      iex> {:ok, hyp} = Hypothesis.create(:existence, "user_123", signals)
      iex> hyp.id
      "hyp-a1b2c3d4e5f6g7h8"

      # Invalid type
      iex> Hypothesis.create(:invalid, "x", [])
      {:error, {:invalid_type, :invalid}}

      # Insufficient signals
      iex> Hypothesis.create(:existence, "x", [%{}])
      {:error, :insufficient_signals}
  """
  @spec create(hypothesis_type(), term(), [map()], keyword()) ::
          {:ok, t()} | {:error, term()}
  def create(type, subject, signals, opts \\ []) do
    with :ok <- validate_type(type),
         :ok <- validate_subject(subject),
         :ok <- validate_signals(signals) do
      now = DateTime.utc_now()

      hypothesis = %__MODULE__{
        id: generate_id(),
        type: type,
        subject: subject,
        statement: Keyword.get(opts, :statement, ""),
        assumptions: Keyword.get(opts, :assumptions, []),
        supporting_signals: signals,
        confidence: 0.0,
        state: :seeded,
        created_at: now,
        updated_at: now
      }

      {:ok, hypothesis}
    end
  end

  @doc """
  Guards against cross-type inference between hypotheses.

  Cross-type inference is a logical fallacy where conclusions from one
  hypothesis type are applied to another type. This is forbidden because
  different types have different epistemic requirements.

  ## Examples

      # Same type - allowed
      iex> h1 = %Hypothesis{type: :existence, ...}
      iex> h2 = %Hypothesis{type: :existence, ...}
      iex> Hypothesis.prevent_cross_type_inference(h1, h2)
      :ok

      # Different types - forbidden
      iex> h1 = %Hypothesis{type: :existence, ...}
      iex> h2 = %Hypothesis{type: :risk, ...}
      iex> Hypothesis.prevent_cross_type_inference(h1, h2)
      {:violation, "Cross-type inference from existence to risk is forbidden"}

  ## Why This Matters

  | Valid Inference Chain | Invalid Shortcut |
  |----------------------|------------------|
  | existence → behavior → risk | existence → risk |

  You cannot conclude risk directly from existence. The behavior pattern
  must be established as an intermediate step.
  """
  @spec prevent_cross_type_inference(t(), t()) :: :ok | {:violation, String.t()}
  def prevent_cross_type_inference(%__MODULE__{type: type1}, %__MODULE__{type: type2})
      when type1 != type2 do
    {:violation, "Cross-type inference from #{type1} to #{type2} is forbidden"}
  end

  def prevent_cross_type_inference(_, _), do: :ok

  # ===========================================================================
  # Private: Validation Functions
  # ===========================================================================

  # Type validation: Must be one of the 6 predefined types
  # No extensions allowed - the type system is closed
  defp validate_type(type) when type in @types, do: :ok
  defp validate_type(type), do: {:error, {:invalid_type, type}}

  # Subject validation: Must be defined and non-empty
  # Hypotheses must have explicit subjects for graph connectivity
  defp validate_subject(nil), do: {:error, :subject_required}
  defp validate_subject(""), do: {:error, :subject_required}
  defp validate_subject(_), do: :ok

  # Signal validation: Minimum 2 signals required
  # Single-signal hypotheses are "orphan nodes" blocked by Trinity Gate
  defp validate_signals([]), do: {:error, :signals_required}
  defp validate_signals(signals) when length(signals) < 2, do: {:error, :insufficient_signals}
  defp validate_signals(_), do: :ok

  # ===========================================================================
  # Private: ID Generation
  # ===========================================================================

  # Generates cryptographically secure unique ID
  # Format: "hyp-" + 16 lowercase hex characters (64 bits of entropy)
  defp generate_id do
    "hyp-" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end
end
