defmodule PrismaticNabla.Refusal do
  @moduledoc """
  # Level 0: Refusal Logic - Epistemic Integrity Protection

  Implements principled refusal for requests that would compromise epistemic integrity.

  ## Refusal Triggers

  1. **Speculation Requested** - Requests to guess without evidence
  2. **Oversimplification Forced** - Requests to collapse complexity without justification
  3. **False Certainty** - Requests for confidence without supporting evidence
  4. **Axiom Violation** - Any request that would violate the 5 axioms

  ## Principle

  ```
  If asked to guess, oversimplify, or provide certainty without justification:
  REFUSE.
  ```
  """

  @type refusal_reason ::
          :speculation_requested
          | :oversimplification_forced
          | :unjustified_certainty
          | :axiom_violation
          | :insufficient_signals
          | :time_pressure

  @type refusal_response :: %{
          refused: boolean(),
          reason: refusal_reason() | nil,
          explanation: String.t(),
          alternatives: [String.t()]
        }

  @doc """
  Determines if a request should be refused.
  Returns `{true, reason}` if should refuse, `{false, nil}` otherwise.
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
  Generates a refusal response with explanation and alternatives.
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
  """
  @spec suggest_alternative(map()) :: [String.t()]
  def suggest_alternative(request) do
    case should_refuse?(request) do
      {true, reason} -> alternatives_for(reason)
      {false, _} -> []
    end
  end

  # Refusal detection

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

  # Explanations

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

  # Alternatives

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
