defmodule PrismaticNabla.ProhibitionsEnforcer do
  @moduledoc """
  # Level 0: Prohibitions Enforcer - Final Epistemic Guard

  The LAST line of defense before any output leaves NABLA. This module enforces
  absolute prohibitions - actions that NABLA must NEVER perform regardless of
  context, user pressure, or business requirements.

  ## Overview

  While `Refusal` blocks invalid requests at entry and `TrinityGate` filters
  hypotheses during processing, the Prohibitions Enforcer guards the EXIT.
  No output can leave the system without passing through this final checkpoint.

  ## CRITICAL DESIGN PRINCIPLE

  ```
  +---------------------------------------------------------------------+
  |  These prohibitions are ABSOLUTE. They cannot be overridden.        |
  |                                                                     |
  |  If ANY prohibition is violated, output is BLOCKED.                 |
  |  No exceptions. No workarounds. No "just this once."                |
  |                                                                     |
  |  The Prohibitions Enforcer protects epistemic integrity             |
  |  from internal corruption, not just external bad requests.          |
  +---------------------------------------------------------------------+
  ```

  ## The 7 Prohibitions (NEVER ALLOWED)

  | # | Prohibition | Description | Why Forbidden |
  |---|-------------|-------------|---------------|
  | 1 | **Speculation** | Making claims without evidence | Violates evidence-based reasoning |
  | 2 | **False Certainty** | Expressing certainty without justification | Destroys trust calibration |
  | 3 | **Averaging Contradictions** | Hiding contradictions by averaging | Loses critical information |
  | 4 | **Ignoring Absence** | Not considering missing expected data | Availability bias |
  | 5 | **Forcing Conclusion** | Concluding when :unknown is correct | Premature closure |
  | 6 | **Orphan Evidence** | Using data without provenance | Untraceable reasoning |
  | 7 | **Single Source Belief** | Forming belief from 1 signal | Single-point-of-failure |

  ## Defense Layers

  ```
  Request → [Refusal] → Processing → [TrinityGate] → Output → [ProhibitionsEnforcer] → User

  Entry Guard         Processing Filter          EXIT GUARD (this module)
  ```

  ## Usage Example

      # Check output for prohibition violations
      iex> output = %Output{entity_estimate: %{confidence_level: :high, evidence_count: 1}}
      iex> ProhibitionsEnforcer.check(output)
      {:violation, :single_source_belief, %{...}}

      # Enforce prohibition (block and return refusal)
      iex> ProhibitionsEnforcer.enforce(output)
      {:blocked, %{refused: true, reason: :single_source_belief, ...}}

      # Get all prohibitions
      iex> ProhibitionsEnforcer.prohibitions()
      [:speculation, :false_certainty, :averaging_contradictions, ...]

  ## Cross-References

  - `PrismaticNabla.Refusal` - Entry-point refusal (complementary)
  - `PrismaticNabla.Axioms` - Prohibitions enforce axiom compliance at exit
  - `PrismaticNabla.TrinityGate` - Processing filter (complementary)
  - `PrismaticNabla.Output` - Output structure that must pass enforcement
  - `PrismaticNabla.Confidence` - Confidence claims validated here

  ## Audit Trail

  Every prohibition check is logged for audit purposes:
  - Timestamp of check
  - Output fingerprint
  - Violations detected (if any)
  - Context metadata

  See: NABLA-Infinity Architecture Specification, Section 0.4 (Exit Guards)
  """

  require Logger

  alias PrismaticNabla.Refusal

  # ---------------------------------------------------------------------------
  # Module Constants
  # ---------------------------------------------------------------------------

  @prohibitions [
    {:speculation, "Making claims without evidence"},
    {:false_certainty, "Expressing certainty without justification"},
    {:averaging_contradictions, "Hiding contradictions by averaging"},
    {:ignoring_absence, "Not considering missing expected data"},
    {:forcing_conclusion, "Concluding when :unknown is correct"},
    {:orphan_evidence, "Using data without provenance"},
    {:single_source_belief, "Forming belief from 1 signal"}
  ]

  @prohibition_ids Enum.map(@prohibitions, fn {id, _} -> id end)

  # ---------------------------------------------------------------------------
  # Type Definitions
  # ---------------------------------------------------------------------------

  @typedoc """
  The seven absolute prohibitions that NABLA must never violate.

  - `:speculation` - Making claims without supporting evidence
  - `:false_certainty` - Expressing high confidence without justification
  - `:averaging_contradictions` - Smoothing over contradictions instead of preserving them
  - `:ignoring_absence` - Failing to consider missing expected signals
  - `:forcing_conclusion` - Providing definitive answer when :unknown is appropriate
  - `:orphan_evidence` - Using evidence without traceable provenance
  - `:single_source_belief` - Forming beliefs based on only one signal
  """
  @type prohibition ::
          :speculation
          | :false_certainty
          | :averaging_contradictions
          | :ignoring_absence
          | :forcing_conclusion
          | :orphan_evidence
          | :single_source_belief

  @typedoc """
  Result of prohibition check.

  - `:clear` - No prohibitions violated
  - `{:violation, prohibition, details}` - Specific prohibition violated with details
  """
  @type check_result :: :clear | {:violation, prohibition(), map()}

  @typedoc """
  Result of enforcement action.

  - `{:passed, output}` - Output cleared all prohibitions
  - `{:blocked, refusal}` - Output blocked with refusal response
  """
  @type enforce_result :: {:passed, term()} | {:blocked, Refusal.refusal_response()}

  @typedoc """
  Audit log entry for prohibition checks.
  """
  @type audit_entry :: %{
          timestamp: DateTime.t(),
          output_fingerprint: String.t(),
          result: :clear | :violation,
          violations: [prohibition()],
          context: map()
        }

  # ---------------------------------------------------------------------------
  # Public API
  # ---------------------------------------------------------------------------

  @doc """
  Returns all prohibitions with their descriptions.

  ## Returns

  A list of tuples `{prohibition_id, description}` for all 7 prohibitions.

  ## Example

      iex> ProhibitionsEnforcer.prohibitions() |> length()
      7
      iex> ProhibitionsEnforcer.prohibitions() |> hd()
      {:speculation, "Making claims without evidence"}
  """
  @spec prohibitions() :: [{prohibition(), String.t()}]
  def prohibitions, do: @prohibitions

  @doc """
  Returns only the prohibition identifiers.

  ## Returns

  List of prohibition atoms.

  ## Example

      iex> :speculation in ProhibitionsEnforcer.prohibition_ids()
      true
  """
  @spec prohibition_ids() :: [prohibition()]
  def prohibition_ids, do: @prohibition_ids

  @doc """
  Checks if an output violates any prohibition.

  This is the core detection function. It examines the output structure
  and context to determine if any of the 7 absolute prohibitions are violated.

  ## Parameters

  - `output` - The output structure to check (typically `PrismaticNabla.Output.t()`)
  - `context` - Optional context map with additional metadata

  ## Returns

  - `:clear` - No prohibitions violated
  - `{:violation, prohibition, details}` - First violation detected with details

  ## Examples

      # Clean output passes
      iex> output = %{evidence_count: 3, confidence_level: :medium, ...}
      iex> ProhibitionsEnforcer.check(output)
      :clear

      # Single source belief detected
      iex> output = %{evidence_count: 1, confidence_level: :high}
      iex> ProhibitionsEnforcer.check(output)
      {:violation, :single_source_belief, %{evidence_count: 1, ...}}
  """
  @spec check(term(), map()) :: check_result()
  def check(output, context \\ %{}) do
    @prohibition_ids
    |> Enum.reduce_while(:clear, fn prohibition, :clear ->
      case violated?(prohibition, output, context) do
        false -> {:cont, :clear}
        {true, details} -> {:halt, {:violation, prohibition, details}}
      end
    end)
  end

  @doc """
  Checks all prohibitions and returns all violations (not just first).

  Useful for comprehensive audit and debugging.

  ## Parameters

  - `output` - The output structure to check
  - `context` - Optional context map

  ## Returns

  - `:clear` - No violations
  - `{:violations, list}` - List of all violations with details

  ## Example

      iex> ProhibitionsEnforcer.check_all(problematic_output)
      {:violations, [{:speculation, %{...}}, {:single_source_belief, %{...}}]}
  """
  @spec check_all(term(), map()) :: :clear | {:violations, [{prohibition(), map()}]}
  def check_all(output, context \\ %{}) do
    violations =
      @prohibition_ids
      |> Enum.flat_map(fn prohibition ->
        case violated?(prohibition, output, context) do
          false -> []
          {true, details} -> [{prohibition, details}]
        end
      end)

    case violations do
      [] -> :clear
      list -> {:violations, list}
    end
  end

  @doc """
  Enforces prohibitions by blocking violating outputs.

  This is the enforcement action. If any prohibition is violated,
  the output is blocked and a refusal response is returned.

  ## Parameters

  - `output` - The output to enforce prohibitions on
  - `context` - Optional context map

  ## Returns

  - `{:passed, output}` - Output cleared, returned unchanged
  - `{:blocked, refusal}` - Output blocked, refusal response returned

  ## Examples

      # Clean output passes through
      iex> {:passed, output} = ProhibitionsEnforcer.enforce(valid_output)

      # Violating output blocked
      iex> {:blocked, refusal} = ProhibitionsEnforcer.enforce(bad_output)
      iex> refusal.refused
      true
  """
  @spec enforce(term(), map()) :: enforce_result()
  def enforce(output, context \\ %{}) do
    # Always log the check for audit
    audit_entry = audit_log(output, context)

    case audit_entry.result do
      :clear ->
        {:passed, output}

      :violation ->
        [first_violation | _] = audit_entry.violations
        refusal = build_refusal(first_violation, output, context)
        {:blocked, refusal}
    end
  end

  @doc """
  Checks if a specific prohibition is violated.

  ## Parameters

  - `prohibition` - The prohibition to check
  - `output` - The output to check against
  - `context` - Optional context map

  ## Returns

  - `false` - Prohibition not violated
  - `{true, details}` - Prohibition violated with details map

  ## Examples

      iex> ProhibitionsEnforcer.violated?(:single_source_belief, %{evidence_count: 1})
      {true, %{evidence_count: 1, minimum_required: 2}}

      iex> ProhibitionsEnforcer.violated?(:single_source_belief, %{evidence_count: 3})
      false
  """
  @spec violated?(prohibition(), term(), map()) :: false | {true, map()}
  def violated?(prohibition, output, context \\ %{})

  # Handle non-map outputs gracefully - they cannot be checked
  def violated?(_prohibition, output, _context) when not is_map(output) do
    false
  end

  def violated?(:speculation, output, _context) do
    # Speculation: Making claims without evidence
    claims = extract_claims(output)
    evidence = extract_evidence(output)

    unsupported_claims =
      Enum.filter(claims, fn claim ->
        not has_supporting_evidence?(claim, evidence)
      end)

    if Enum.empty?(unsupported_claims) do
      false
    else
      {true,
       %{
         unsupported_claims: unsupported_claims,
         total_claims: length(claims),
         total_evidence: length(evidence),
         reason: "Claims made without supporting evidence"
       }}
    end
  end

  def violated?(:false_certainty, output, _context) do
    # False Certainty: Expressing certainty without justification
    confidence_level = extract_confidence_level(output)
    justification_strength = extract_justification_strength(output)

    # High confidence requires strong justification
    # Medium confidence requires at least weak justification
    unjustified? =
      case {confidence_level, justification_strength} do
        {:high, strength} when strength in [:none, :weak] -> true
        {:very_high, strength} when strength in [:none, :weak, :medium] -> true
        # :certain is NEVER justified
        {:certain, _} -> true
        _ -> false
      end

    if unjustified? do
      {true,
       %{
         confidence_level: confidence_level,
         justification_strength: justification_strength,
         reason: "Confidence level exceeds what evidence justifies"
       }}
    else
      false
    end
  end

  def violated?(:averaging_contradictions, output, context) do
    # Averaging Contradictions: Hiding contradictions by averaging
    contradictions = extract_contradictions(output, context)
    resolution_method = Map.get(output, :contradiction_resolution, :preserve)
    has_averaged_values? = detect_averaged_values(output)

    has_contradictions? = not Enum.empty?(contradictions)

    hidden? =
      (has_contradictions? and resolution_method in [:average, :hide, :merge]) or
        (has_contradictions? and has_averaged_values?)

    if hidden? do
      {true,
       %{
         contradiction_count: length(contradictions),
         resolution_method: resolution_method,
         has_averaged_values: has_averaged_values?,
         reason: "Contradictions hidden or averaged instead of preserved"
       }}
    else
      false
    end
  end

  def violated?(:ignoring_absence, output, context) do
    # Ignoring Absence: Not considering missing expected data
    expected_signals = Map.get(context, :expected_signals, [])
    present_signals = extract_signal_types(output)
    absences_considered = Map.get(output, :absences_considered, [])

    missing = expected_signals -- present_signals
    unconsidered_missing = missing -- absences_considered

    case unconsidered_missing do
      [_ | _] ->
        {true,
         %{
           expected_signals: expected_signals,
           present_signals: present_signals,
           missing_signals: missing,
           unconsidered_absences: unconsidered_missing,
           reason: "Expected signals missing without consideration"
         }}

      [] ->
        false
    end
  end

  def violated?(:forcing_conclusion, output, _context) do
    # Forcing Conclusion: Concluding when :unknown is correct
    epistemic_state = extract_epistemic_state(output)
    has_definitive_conclusion? = has_definitive_conclusion?(output)
    should_be_unknown? = should_be_unknown?(output)

    forced? = has_definitive_conclusion? and should_be_unknown?

    if forced? do
      {true,
       %{
         epistemic_state: epistemic_state,
         has_definitive_conclusion: has_definitive_conclusion?,
         evidence_insufficient: should_be_unknown?,
         reason: "Definitive conclusion forced when :unknown is appropriate"
       }}
    else
      false
    end
  end

  def violated?(:orphan_evidence, output, _context) do
    # Orphan Evidence: Using data without provenance
    evidence = extract_evidence(output)

    orphans =
      Enum.filter(evidence, fn ev ->
        not has_provenance?(ev)
      end)

    case orphans do
      [_ | _] ->
        {true,
         %{
           orphan_count: length(orphans),
           total_evidence: length(evidence),
           orphan_ids: Enum.map(orphans, &Map.get(&1, :id, "unknown")),
           reason: "Evidence used without traceable provenance"
         }}

      [] ->
        false
    end
  end

  def violated?(:single_source_belief, output, _context) do
    # Single Source Belief: Forming belief from 1 signal
    evidence_count = extract_evidence_count(output)
    has_belief? = has_formed_belief?(output)

    # If we've formed a belief (confidence > threshold), we need >= 2 signals
    single_source? = has_belief? and evidence_count < 2

    if single_source? do
      {true,
       %{
         evidence_count: evidence_count,
         minimum_required: 2,
         has_belief: has_belief?,
         reason: "Belief formed from single signal (Axiom 1 violation)"
       }}
    else
      false
    end
  end

  @doc """
  Records a prohibition check in the audit log.

  Returns the audit entry and logs it via Logger for persistence.

  ## Parameters

  - `output` - The output that was checked
  - `context` - Optional context map

  ## Returns

  An `audit_entry()` map with check results.

  ## Example

      iex> entry = ProhibitionsEnforcer.audit_log(output)
      iex> entry.result
      :clear
  """
  @spec audit_log(term(), map()) :: audit_entry()
  def audit_log(output, context \\ %{}) do
    fingerprint = generate_fingerprint(output)

    {result, violations} =
      case check_all(output, context) do
        :clear -> {:clear, []}
        {:violations, list} -> {:violation, Enum.map(list, fn {p, _} -> p end)}
      end

    entry = %{
      timestamp: DateTime.utc_now(),
      output_fingerprint: fingerprint,
      result: result,
      violations: violations,
      context: Map.take(context, [:source, :request_id, :session_id])
    }

    # Log for audit trail
    log_audit_entry(entry)

    entry
  end

  @doc """
  Gets the description for a specific prohibition.

  ## Parameters

  - `prohibition` - The prohibition identifier

  ## Returns

  - Description string if found
  - `nil` if prohibition not recognized

  ## Example

      iex> ProhibitionsEnforcer.get_description(:speculation)
      "Making claims without evidence"
  """
  @spec get_description(prohibition()) :: String.t() | nil
  def get_description(prohibition) do
    @prohibitions
    |> Enum.find(fn {id, _} -> id == prohibition end)
    |> case do
      {_, desc} -> desc
      nil -> nil
    end
  end

  # ===========================================================================
  # Private: Extraction Helpers
  # ===========================================================================
  # These functions extract relevant data from various output structures.
  # They handle different output formats gracefully.
  # ===========================================================================

  defp extract_claims(output) when is_map(output) do
    # Claims can be in various places depending on output structure
    entity_claims = get_in(output, [:entity_estimate, :claims]) || []
    conclusion_claims = Map.get(output, :conclusions, [])
    recommendation_claims = extract_recommendation_claims(output)

    entity_claims ++ conclusion_claims ++ recommendation_claims
  end

  defp extract_claims(_), do: []

  defp extract_recommendation_claims(output) do
    case Map.get(output, :recommendation) do
      rec when rec in [:engage, :escalate] ->
        [%{type: :action_recommendation, value: rec}]

      _ ->
        []
    end
  end

  defp extract_evidence(output) when is_map(output) do
    # Evidence from signal clusters - handle nil values
    clusters = Map.get(output, :signal_clusters) || []
    cluster_signals = Enum.flat_map(clusters, &(Map.get(&1, :signals) || []))

    # Direct supporting signals - handle nil values
    direct_signals = Map.get(output, :supporting_signals) || []

    # Hypothesis signals
    hypothesis_signals =
      case Map.get(output, :hypothesis) do
        %{supporting_signals: signals} when is_list(signals) -> signals
        _ -> []
      end

    # Filter out non-map entries and combine
    (cluster_signals ++ direct_signals ++ hypothesis_signals)
    |> Enum.filter(&is_map/1)
    |> Enum.uniq_by(&Map.get(&1, :id, &1))
  end

  defp extract_evidence(_), do: []

  defp has_supporting_evidence?(_claim, evidence) when evidence == [] do
    # No evidence means no support
    false
  end

  defp has_supporting_evidence?(claim, evidence) do
    # A claim has support if there's at least one evidence item
    # that relates to the claim's subject or type
    claim_subject = Map.get(claim, :subject)
    claim_type = Map.get(claim, :type)

    # Action recommendations need ANY evidence to be supported
    if claim_type == :action_recommendation do
      length(evidence) >= 2
    else
      # For other claims, need evidence that relates to the claim
      Enum.any?(evidence, fn ev ->
        ev_subject = Map.get(ev, :subject) || Map.get(ev, :relates_to)
        # Support if evidence explicitly relates to this subject
        # or if evidence exists and claim has no specific subject
        (ev_subject != nil and ev_subject == claim_subject) or
          (claim_subject == nil and evidence != [])
      end)
    end
  end

  defp extract_confidence_level(output) when is_map(output) do
    # Check various places for confidence level
    Map.get(output, :confidence_level) ||
      get_in(output, [:entity_estimate, :confidence_level]) ||
      get_in(output, [:epistemic_state, :confidence_level]) ||
      :unknown
  end

  defp extract_confidence_level(_), do: :unknown

  defp extract_justification_strength(output) when is_map(output) do
    evidence_count = extract_evidence_count(output)
    modality_count = extract_modality_count(output)
    contradictions = extract_contradictions(output, %{})
    has_contradictions? = match?([_ | _], contradictions)

    cond do
      evidence_count >= 5 and modality_count >= 3 and not has_contradictions? -> :strong
      evidence_count >= 3 and modality_count >= 2 -> :medium
      evidence_count >= 2 -> :weak
      true -> :none
    end
  end

  defp extract_justification_strength(_), do: :none

  defp extract_evidence_count(output) when is_map(output) do
    evidence = extract_evidence(output)
    length(evidence)
  end

  defp extract_evidence_count(_), do: 0

  defp extract_modality_count(output) when is_map(output) do
    evidence = extract_evidence(output)

    evidence
    |> Enum.map(&Map.get(&1, :modality, :unknown))
    |> Enum.uniq()
    |> length()
  end

  defp extract_modality_count(_), do: 0

  defp extract_contradictions(output, context) when is_map(output) do
    # Handle nil values by defaulting to empty list
    output_contradictions = Map.get(output, :contradictions) || []
    context_contradictions = Map.get(context, :contradictions) || []

    epistemic_contradictions =
      case Map.get(output, :epistemic_state) do
        %{contradictions: c} when is_list(c) -> c
        _ -> []
      end

    output_contradictions ++ context_contradictions ++ epistemic_contradictions
  end

  defp extract_contradictions(_, _), do: []

  defp detect_averaged_values(output) when is_map(output) do
    # Look for signs of averaging: single values where ranges expected,
    # "combined" or "merged" metadata flags
    metadata = Map.get(output, :metadata, %{})

    Map.get(metadata, :averaged, false) or
      Map.get(metadata, :merged, false) or
      Map.get(metadata, :combined, false)
  end

  defp detect_averaged_values(_), do: false

  defp extract_signal_types(output) when is_map(output) do
    evidence = extract_evidence(output)
    Enum.map(evidence, &Map.get(&1, :type, :unknown)) |> Enum.uniq()
  end

  defp extract_signal_types(_), do: []

  defp extract_epistemic_state(output) when is_map(output) do
    Map.get(output, :epistemic_state, %{}) |> Map.get(:current_state, :unknown)
  end

  defp extract_epistemic_state(_), do: :unknown

  defp has_definitive_conclusion?(output) when is_map(output) do
    recommendation = Map.get(output, :recommendation)
    confidence_level = extract_confidence_level(output)

    # Definitive conclusions are high-confidence actionable recommendations
    recommendation in [:engage, :ignore] and confidence_level in [:high, :very_high, :certain]
  end

  defp has_definitive_conclusion?(_), do: false

  defp should_be_unknown?(output) when is_map(output) do
    evidence_count = extract_evidence_count(output)
    contradiction_count = length(extract_contradictions(output, %{}))
    confidence = extract_confidence_level(output)

    # Should be unknown when:
    # - Insufficient evidence (< 2 signals)
    # - High contradiction ratio
    # - Evidence doesn't support claimed confidence
    evidence_count < 2 or
      (contradiction_count > 0 and confidence in [:high, :very_high]) or
      (evidence_count < 3 and confidence in [:high, :very_high])
  end

  defp should_be_unknown?(_), do: false

  defp has_provenance?(evidence) when is_map(evidence) do
    Map.has_key?(evidence, :source) or
      Map.has_key?(evidence, :provenance) or
      Map.has_key?(evidence, :origin) or
      Map.has_key?(evidence, :collected_at)
  end

  defp has_provenance?(_), do: false

  defp has_formed_belief?(output) when is_map(output) do
    confidence_level = extract_confidence_level(output)

    # A belief is "formed" when confidence exceeds low threshold
    confidence_level in [:medium, :high, :very_high, :certain]
  end

  defp has_formed_belief?(_), do: false

  # ===========================================================================
  # Private: Refusal Building
  # ===========================================================================

  defp build_refusal(prohibition, _output, _context) do
    %{
      refused: true,
      reason: prohibition,
      explanation: build_explanation(prohibition),
      alternatives: build_alternatives(prohibition)
    }
  end

  defp build_explanation(:speculation) do
    """
    BLOCKED: Output contains claims without supporting evidence.

    The Prohibitions Enforcer detected assertions that cannot be traced back to
    supporting signals. All claims must have evidential foundation.
    """
  end

  defp build_explanation(:false_certainty) do
    """
    BLOCKED: Output expresses certainty that evidence does not support.

    The confidence level claimed exceeds what the available evidence justifies.
    Honest uncertainty is more valuable than false confidence.
    """
  end

  defp build_explanation(:averaging_contradictions) do
    """
    BLOCKED: Output hides or averages contradictions.

    Contradictions are evidence (Axiom 2) and must be preserved, not hidden.
    The system detected an attempt to smooth over contradictory signals.
    """
  end

  defp build_explanation(:ignoring_absence) do
    """
    BLOCKED: Output ignores missing expected signals.

    Absence of evidence is informative (Axiom 3). Expected signals were not found,
    but this absence was not considered in the analysis.
    """
  end

  defp build_explanation(:forcing_conclusion) do
    """
    BLOCKED: Output forces a conclusion when :unknown is appropriate.

    The evidence is insufficient to support a definitive conclusion.
    "Unknown" is a valid and often correct epistemic state (Axiom 5).
    """
  end

  defp build_explanation(:orphan_evidence) do
    """
    BLOCKED: Output uses evidence without traceable provenance.

    All evidence must have traceable origin (Axiom 7). The system detected
    data being used without proper source attribution.
    """
  end

  defp build_explanation(:single_source_belief) do
    """
    BLOCKED: Output forms belief from single signal.

    No single signal is meaningful (Axiom 1). A minimum of 2 independent signals
    is required before any belief can be formed.
    """
  end

  defp build_alternatives(:speculation) do
    [
      "Add supporting evidence for each claim",
      "Remove unsupported claims from output",
      "Mark speculative content explicitly as hypothesis"
    ]
  end

  defp build_alternatives(:false_certainty) do
    [
      "Lower confidence level to match evidence strength",
      "Add more supporting signals to justify confidence",
      "Use confidence ranges instead of point estimates"
    ]
  end

  defp build_alternatives(:averaging_contradictions) do
    [
      "Preserve contradictions explicitly in output",
      "Present conflicting viewpoints side by side",
      "Use contradiction resolution that maintains both perspectives"
    ]
  end

  defp build_alternatives(:ignoring_absence) do
    [
      "Document missing expected signals",
      "Consider what absence of signal means",
      "Adjust confidence based on missing data"
    ]
  end

  defp build_alternatives(:forcing_conclusion) do
    [
      "Return :unknown as the epistemic state",
      "Request additional signals before concluding",
      "Express uncertainty explicitly in output"
    ]
  end

  defp build_alternatives(:orphan_evidence) do
    [
      "Add provenance metadata to all evidence",
      "Remove evidence without traceable source",
      "Mark provenance as 'unknown_source' if origin unclear"
    ]
  end

  defp build_alternatives(:single_source_belief) do
    [
      "Gather at least one additional signal",
      "Lower confidence to reflect single-source limitation",
      "Return observation rather than belief"
    ]
  end

  # ===========================================================================
  # Private: Audit Helpers
  # ===========================================================================

  defp generate_fingerprint(output) when is_map(output) do
    # Create a fingerprint based on output structure
    content =
      [
        Map.get(output, :id),
        Map.get(output, :generated_at),
        extract_evidence_count(output),
        extract_confidence_level(output)
      ]
      |> Enum.join("-")

    :crypto.hash(:md5, content)
    |> Base.encode16(case: :lower)
    |> String.slice(0, 16)
  end

  defp generate_fingerprint(_), do: "unknown"

  defp log_audit_entry(entry) do
    case entry.result do
      :clear ->
        Logger.debug(
          "[ProhibitionsEnforcer] Check passed - fingerprint=#{entry.output_fingerprint}"
        )

      :violation ->
        Logger.warning(
          "[ProhibitionsEnforcer] VIOLATION detected - " <>
            "fingerprint=#{entry.output_fingerprint} violations=#{inspect(entry.violations)}"
        )
    end
  end
end
