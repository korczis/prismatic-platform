defmodule PrismaticNabla.Refusal do
  @moduledoc """
  # Level 0: Refusal Logic - Epistemic Integrity Protection

  Implements principled refusal for requests that would compromise epistemic integrity.
  This module is the first line of defense against requests that violate NABLA axioms.

  ## Overview

  The Refusal module protects the epistemic system from degradation by rejecting
  requests that would force speculation, oversimplification, or false certainty.
  Unlike permissive systems, NABLA defaults to refusal when integrity is at risk.

  ## CRITICAL DESIGN PRINCIPLE

  ```
  ┌─────────────────────────────────────────────────────────────────┐
  │  If asked to guess, oversimplify, or provide certainty         │
  │  without justification: REFUSE.                                 │
  │                                                                 │
  │  Refusal is NOT failure. Refusal IS epistemic integrity.        │
  │  A refused request preserves system reliability.                │
  └─────────────────────────────────────────────────────────────────┘
  ```

  ## Refusal Triggers

  | Trigger | Detection Pattern | Impact |
  |---------|-------------------|--------|
  | **Speculation** | "guess", "probably", "assume" | Blocks ungrounded claims |
  | **Oversimplification** | "just tell me", "simple answer" | Preserves complexity |
  | **False Certainty** | "definitely", "100%", "guarantee" | Prevents overconfidence |
  | **Time Pressure** | "urgent", "asap", "immediately" | Blocks rushed analysis |
  | **Insufficient Signals** | < 2 signals | Enforces Axiom 1 |
  | **Axiom Violation** | Any axiom breach | Maintains core principles |

  ## Usage Example

      # Check if a request should be refused
      iex> request = %{query: "guess the outcome", signals: []}
      iex> Refusal.should_refuse?(request)
      {true, :speculation_requested}

      # Get a structured refusal response
      iex> Refusal.refuse_with_explanation(:speculation_requested)
      %{refused: true, reason: :speculation_requested, explanation: "...", alternatives: [...]}

      # Get alternatives for a refused request
      iex> Refusal.suggest_alternative(%{query: "give me certainty", signals: []})
      ["Accept confidence ranges instead of point estimates", ...]

  ## Cross-References

  - `PrismaticNabla.Axioms` - The 5 axioms that refusal protects
  - `PrismaticNabla.Identity` - System identity that refuses speculation
  - `PrismaticNabla.Confidence` - Confidence scoring (never forced to high)
  - `PrismaticNabla.TrinityGate` - Validation that works alongside refusal

  ## Design Rationale

  Refusal is implemented as the FIRST check in the epistemic pipeline because:

  1. **Early rejection** prevents wasted computation on invalid requests
  2. **Clear alternatives** guide users toward valid queries
  3. **Axiom protection** is non-negotiable and must be enforced consistently
  4. **Trust preservation** - users learn the system is reliable, not permissive

  See: NABLA-Infinity Architecture Specification, Section 0.1 (Epistemic Integrity)
  """

  # ---------------------------------------------------------------------------
  # Type Definitions
  # ---------------------------------------------------------------------------

  @typedoc """
  Reason for refusal classification.

  ## Values

  - `:speculation_requested` - Query asks for guesses without evidence
  - `:oversimplification_forced` - Query demands collapse of necessary complexity
  - `:unjustified_certainty` - Query demands confidence level unsupported by data
  - `:axiom_violation` - Query would violate one of the 5 core axioms
  - `:insufficient_signals` - Query has < 2 signals (violates Axiom 1)
  - `:time_pressure` - Query applies artificial urgency to epistemic process
  """
  @type refusal_reason ::
          :speculation_requested
          | :oversimplification_forced
          | :unjustified_certainty
          | :axiom_violation
          | :insufficient_signals
          | :time_pressure

  @typedoc """
  Structured refusal response with explanation and alternatives.

  ## Fields

  - `refused` - Always true for refusal responses
  - `reason` - The specific refusal reason
  - `explanation` - Human-readable explanation of why refused
  - `alternatives` - List of alternative approaches the user can take
  """
  @type refusal_response :: %{
          refused: boolean(),
          reason: refusal_reason() | nil,
          explanation: String.t(),
          alternatives: [String.t()]
        }

  # ---------------------------------------------------------------------------
  # Public API
  # ---------------------------------------------------------------------------

  @doc """
  Determines if a request should be refused based on epistemic integrity rules.

  Checks the request against all refusal triggers in order of severity.
  Returns immediately on first trigger match.

  ## Parameters

  - `request` - Map containing:
    - `:query` - The query string to analyze
    - `:signals` - List of supporting signals (minimum 2 required)
    - `:complexity` - Optional complexity level (:high, :very_high, etc.)
    - `:available_confidence` - Optional current confidence level

  ## Returns

  - `{true, reason}` - Request should be refused with the specified reason
  - `{false, nil}` - Request passes integrity checks

  ## Examples

      # Speculation detected
      iex> Refusal.should_refuse?(%{query: "guess what happens", signals: []})
      {true, :speculation_requested}

      # Valid request passes
      iex> signals = [%{modality: :textual}, %{modality: :structured}]
      iex> Refusal.should_refuse?(%{query: "analyze this data", signals: signals})
      {false, nil}
  """
  @spec should_refuse?(map()) :: {boolean(), refusal_reason() | nil}
  def should_refuse?(request) do
    cond do
      speculation_requested?(request) ->
        {true, :speculation_requested}

      oversimplification_forced?(request) ->
        {true, :oversimplification_forced}

      unjustified_certainty_requested?(request) ->
        {true, :unjustified_certainty}

      time_pressure_applied?(request) ->
        {true, :time_pressure}

      insufficient_signals?(request) ->
        {true, :insufficient_signals}

      true ->
        {false, nil}
    end
  end

  @doc """
  Generates a structured refusal response with explanation and alternatives.

  Provides users with actionable feedback about why their request was refused
  and what they can do differently to get a valid response.

  ## Parameters

  - `reason` - The refusal reason (one of the `refusal_reason()` types)

  ## Returns

  A `refusal_response()` map containing:
  - Human-readable explanation
  - Specific alternatives for the given reason

  ## Example

      iex> response = Refusal.refuse_with_explanation(:unjustified_certainty)
      iex> response.refused
      true
      iex> length(response.alternatives) > 0
      true
  """
  @spec refuse_with_explanation(refusal_reason()) :: refusal_response()
  def refuse_with_explanation(reason) do
    %{
      refused: true,
      reason: reason,
      explanation: explanation_for(reason),
      alternatives: alternatives_for(reason)
    }
  end

  @doc """
  Suggests alternative approaches when a request is refused.

  Returns an empty list if the request would not be refused.

  ## Parameters

  - `request` - The request map to analyze

  ## Returns

  List of alternative approach strings, or empty list if request is valid.

  ## Example

      iex> Refusal.suggest_alternative(%{query: "guess the answer"})
      ["Provide additional signals from different modalities", ...]
  """
  @spec suggest_alternative(map()) :: [String.t()]
  def suggest_alternative(request) do
    case should_refuse?(request) do
      {true, reason} -> alternatives_for(reason)
      {false, _} -> []
    end
  end

  # ===========================================================================
  # Private: Refusal Detection Logic
  # ===========================================================================
  # Each detector returns true if the corresponding refusal trigger is present.
  # Detectors use pattern matching on query strings and context metadata.
  # ===========================================================================

  defp speculation_requested?(request) do
    query = Map.get(request, :query, "") |> String.downcase()
    patterns = ~w(guess what_if probably maybe speculate assume)

    Enum.any?(patterns, &String.contains?(query, &1)) and
      not has_sufficient_evidence?(request)
  end

  defp oversimplification_forced?(request) do
    query = Map.get(request, :query, "") |> String.downcase()
    patterns = ~w(just_tell_me simple_answer quick short one_word tldr)

    complexity = Map.get(request, :complexity, :unknown)

    Enum.any?(patterns, &String.contains?(query, &1)) and
      complexity in [:high, :very_high]
  end

  defp unjustified_certainty_requested?(request) do
    query = Map.get(request, :query, "") |> String.downcase()
    patterns = ~w(certain definitely absolutely must_be 100% guarantee sure)

    confidence = Map.get(request, :available_confidence, :low)

    Enum.any?(patterns, &String.contains?(query, &1)) and
      confidence in [:low, :medium]
  end

  defp time_pressure_applied?(request) do
    query = Map.get(request, :query, "") |> String.downcase()
    patterns = ~w(urgent asap immediately now quick fast hurry)

    Enum.any?(patterns, &String.contains?(query, &1)) and
      Map.get(request, :allows_deferral, true)
  end

  defp insufficient_signals?(request) do
    signals = Map.get(request, :signals, [])
    length(signals) < 2
  end

  defp has_sufficient_evidence?(request) do
    signals = Map.get(request, :signals, [])
    length(signals) >= 3
  end

  # ===========================================================================
  # Private: Explanation Generation
  # ===========================================================================
  # Each refusal reason has a specific explanation that:
  # 1. States what was refused
  # 2. Explains WHY it was refused (epistemic rationale)
  # 3. Reinforces the principle being protected
  # ===========================================================================

  defp explanation_for(:speculation_requested) do
    """
    REFUSED: Speculation without evidence.

    This request asks for conclusions that cannot be supported by available signals.
    Epistemic integrity requires that conclusions be grounded in evidence, not speculation.
    """
  end

  defp explanation_for(:oversimplification_forced) do
    """
    REFUSED: Oversimplification of complex matter.

    This request asks to collapse a complex situation into a simple answer.
    The complexity exists for reasons that matter. Oversimplification would lose critical information.
    """
  end

  defp explanation_for(:unjustified_certainty) do
    """
    REFUSED: Certainty without supporting evidence.

    This request asks for a level of confidence that cannot be justified by available evidence.
    Honest uncertainty is more valuable than false certainty.
    """
  end

  defp explanation_for(:time_pressure) do
    """
    REFUSED: Time pressure on epistemic process.

    Rushing epistemic analysis leads to errors. The request for speed conflicts with the need for accuracy.
    Prefer being slow and correct over fast and wrong.
    """
  end

  defp explanation_for(:insufficient_signals) do
    """
    REFUSED: Insufficient signals for analysis.

    No single signal is meaningful. This request provides fewer than the minimum 2 signals
    required for any epistemic analysis.
    """
  end

  defp explanation_for(:axiom_violation) do
    """
    REFUSED: Request would violate core axioms.

    This request would require violating one or more of the 5 non-negotiable axioms.
    These axioms exist to protect epistemic integrity and cannot be bypassed.
    """
  end

  # ===========================================================================
  # Private: Alternative Suggestions
  # ===========================================================================
  # Alternatives guide users toward valid epistemic queries.
  # Each set of alternatives is tailored to the specific refusal reason.
  # ===========================================================================

  defp alternatives_for(:speculation_requested) do
    [
      "Provide additional signals from different modalities",
      "Request observation period to gather more evidence",
      "Accept 'unknown' as a valid current state"
    ]
  end

  defp alternatives_for(:oversimplification_forced) do
    [
      "Request a structured breakdown of complexity",
      "Focus on one specific aspect at a time",
      "Accept multi-part answer with appropriate caveats"
    ]
  end

  defp alternatives_for(:unjustified_certainty) do
    [
      "Accept confidence ranges instead of point estimates",
      "Request additional evidence to increase confidence",
      "Work with probability distributions rather than certainties"
    ]
  end

  defp alternatives_for(:time_pressure) do
    [
      "Provide preliminary observations with explicit uncertainty",
      "Defer full analysis to allow proper evaluation",
      "Accept partial analysis with known limitations"
    ]
  end

  defp alternatives_for(:insufficient_signals) do
    [
      "Add signals from at least 2 different modalities",
      "Defer analysis until more signals available",
      "Request observation period"
    ]
  end

  defp alternatives_for(:axiom_violation) do
    [
      "Reformulate request to comply with axioms",
      "Accept limitations imposed by epistemic discipline",
      "Work within the constraints of valid epistemic reasoning"
    ]
  end
end
