defmodule Prismatic.DecisionPipeline.Adapters.OsintEuInstitutions do
  @moduledoc """
  Adapter mapping EU institutional OSINT outputs (RiskAssessor, voting
  patterns, procurement records, compliance monitoring) onto the
  canonical decision pipeline.

  ## Design constraint

  This adapter does NOT call into `prismatic_osint_eu_institutions`.
  Callers run their own scoring code (RiskAssessor, VotingAnalyzer,
  ProcurementMatcher, ComplianceMonitor) and hand the resulting maps to
  `score_via_pipeline/1`.

  ## Graceful sparse handling

  When all four optional input slots are nil/empty, the adapter returns a
  decision with verdict `:insufficient_input` rather than crashing or
  pretending to score nothing.

  ## Input shape

      %{
        domain: :osint_eu_institutions,
        entity_id: String.t() | nil,           # EU VAT number / MEP id
        risk_assessment: %{                    # output of RiskAssessor.assess_comprehensive_risk/1
          score: 0.0..1.0,
          level: atom(),
          factors: [String.t()]
        } | nil,
        voting_pattern: %{                     # output of VotingAnalyzer.analyze_voting_patterns/1
          consistency_score: 0.0..1.0,
          topic_alignment: map()
        } | nil,
        procurement_record: %{                 # output of ProcurementMatcher
          total_contracts: non_neg_integer(),
          success_rate: 0.0..1.0
        } | nil,
        compliance_status: %{                  # output of ComplianceMonitor.check_compliance/2
          overall_status: :compliant | :non_compliant | :unknown,
          alerts: [map()]
        } | nil,
        decision_case_id: String.t() | nil
      }

  ## Output shape

      %{
        decision: Prismatic.Decision.t(),
        scorecard: %{
          decision_case_id: String.t() | nil,
          entity_id: String.t() | nil,
          overall_score: 0..100,
          confidence: 0.0..1.0,
          level: :low | :medium | :high | :critical,
          alert_count: non_neg_integer()
        },
        recommendation: %{
          verdict: String.t(),
          confidence: 0.0..1.0,
          eu_compliance_level: String.t(),
          summary: String.t()
        }
      }
  """

  alias Prismatic.Decision
  alias Prismatic.DecisionPipeline.{Utilities, Verdicts}

  @typedoc "EU-Institutions-shaped input as accepted by `score_via_pipeline/1`."
  @type eu_input :: %{
          optional(:entity_id) => String.t(),
          optional(:risk_assessment) => map() | nil,
          optional(:voting_pattern) => map() | nil,
          optional(:procurement_record) => map() | nil,
          optional(:compliance_status) => map() | nil,
          optional(:decision_case_id) => String.t()
        }

  @typedoc "EU-Institutions result wrapping a Decision plus scorecard + recommendation."
  @type eu_result :: %{
          decision: Decision.t(),
          scorecard: map(),
          recommendation: map()
        }

  @doc """
  Run an EU-Institutions-shaped input through the canonical pipeline.

  Returns `{:error, decision}` with `decision.decision == :insufficient_input`
  when no risk_assessment, voting_pattern, procurement_record, OR
  compliance_status is supplied. The pipeline is not engaged in that case
  — there's nothing to reason about.
  """
  @spec score_via_pipeline(eu_input(), keyword()) ::
          {:ok, eu_result()} | {:error, Decision.t()}
  def score_via_pipeline(eu_input, opts \\ []) when is_map(eu_input) do
    if all_inputs_empty?(eu_input) do
      insufficient_input_decision(eu_input, opts)
    else
      run_pipeline(eu_input, opts)
    end
  end

  defp run_pipeline(eu_input, opts) do
    pipeline_input = to_pipeline_input(eu_input)

    pipeline_opts =
      opts
      |> Keyword.put_new(:source, :osint_eu_institutions_adapter)
      |> Keyword.put_new(:verdict_fn, &eu_verdict/1)

    case Prismatic.DecisionPipeline.run(pipeline_input, pipeline_opts) do
      {:ok, decision} ->
        {:ok,
         %{
           decision: decision,
           scorecard: to_scorecard(decision, eu_input),
           recommendation: to_recommendation(decision)
         }}

      {:error, decision} ->
        {:error, decision}
    end
  end

  defp insufficient_input_decision(eu_input, opts) do
    decision =
      eu_input
      |> Map.put(:domain, :osint_eu_institutions)
      |> Decision.new(Keyword.merge([source: :osint_eu_institutions_adapter], opts))
      |> Map.put(:decision, :insufficient_input)
      |> Map.put(:stage, :complete)
      |> Decision.put_error(
        :osint_eu_institutions_adapter,
        :no_inputs_supplied
      )

    {:error, decision}
  end

  @doc """
  Translate EU input into the canonical pipeline input shape.
  """
  @spec to_pipeline_input(eu_input()) :: map()
  def to_pipeline_input(eu_input) do
    risk = Map.get(eu_input, :risk_assessment)
    voting = Map.get(eu_input, :voting_pattern)
    procurement = Map.get(eu_input, :procurement_record)
    compliance = Map.get(eu_input, :compliance_status)

    %{
      domain: :osint_eu_institutions,
      evidence: [risk, voting, procurement, compliance] |> Enum.reject(&is_nil/1),
      signals: build_signals(risk, voting, procurement, compliance),
      hypotheses: [%{id: :eu_proceed, label: "Safe for EU institutional engagement", prior: 0.6}],
      weights: %{
        risk: 0.30,
        compliance: 0.30,
        voting_alignment: 0.15,
        procurement: 0.15,
        legitimacy: 0.10
      },
      context: %{
        decision_case_id: Map.get(eu_input, :decision_case_id),
        entity_id: Map.get(eu_input, :entity_id)
      },
      priors: %{eu_proceed: 0.55}
    }
  end

  @doc "Build canonical signals from EU module outputs."
  @spec build_signals(map() | nil, map() | nil, map() | nil, map() | nil) :: [map()]
  def build_signals(risk, voting, procurement, compliance) do
    []
    |> add_risk_signal(risk)
    |> add_voting_signal(voting)
    |> add_procurement_signal(procurement)
    |> add_compliance_signal(compliance)
    |> Enum.reverse()
  end

  defp add_risk_signal(signals, nil), do: signals

  defp add_risk_signal(signals, %{level: :critical}) do
    [
      %{
        category: :risk,
        direction: :refutes,
        strength: 0.95,
        hypothesis_id: :eu_proceed,
        summary: "Critical EU regulatory risk"
      }
      | signals
    ]
  end

  defp add_risk_signal(signals, %{score: score}) when is_number(score) do
    direction = if score >= 0.5, do: :refutes, else: :supports
    strength = if direction == :refutes, do: Utilities.clamp01(score), else: Utilities.clamp01(1.0 - score)

    [
      %{
        category: :risk,
        direction: direction,
        strength: strength,
        hypothesis_id: :eu_proceed,
        summary: "Aggregated EU risk: #{Float.round(score * 1.0, 2)}"
      }
      | signals
    ]
  end

  defp add_risk_signal(signals, _), do: signals

  defp add_voting_signal(signals, nil), do: signals

  defp add_voting_signal(signals, %{consistency_score: c}) when is_number(c) and c >= 0.85 do
    [
      %{
        category: :voting_alignment,
        direction: :refutes,
        strength: Utilities.clamp01(c),
        hypothesis_id: :eu_proceed,
        summary: "Highly aligned voting (consistency #{Float.round(c * 1.0, 2)})"
      }
      | signals
    ]
  end

  defp add_voting_signal(signals, %{consistency_score: c}) when is_number(c) do
    [
      %{
        category: :voting_alignment,
        direction: :supports,
        strength: Utilities.clamp01(1.0 - c),
        hypothesis_id: :eu_proceed,
        summary: "Voting consistency: #{Float.round(c * 1.0, 2)}"
      }
      | signals
    ]
  end

  defp add_voting_signal(signals, _), do: signals

  defp add_procurement_signal(signals, nil), do: signals

  defp add_procurement_signal(signals, %{success_rate: rate}) when is_number(rate) do
    [
      %{
        category: :legitimacy,
        direction: :supports,
        strength: Utilities.clamp01(rate),
        hypothesis_id: :eu_proceed,
        summary: "EU procurement success rate: #{Float.round(rate * 100, 1)}%"
      }
      | signals
    ]
  end

  defp add_procurement_signal(signals, %{total_contracts: count}) when is_integer(count) and count > 10 do
    [
      %{
        category: :procurement,
        direction: :refutes,
        strength: 0.5,
        hypothesis_id: :eu_proceed,
        summary: "High EU procurement activity (#{count} contracts)"
      }
      | signals
    ]
  end

  defp add_procurement_signal(signals, _), do: signals

  defp add_compliance_signal(signals, nil), do: signals

  defp add_compliance_signal(signals, %{overall_status: :non_compliant} = c) do
    alerts = Map.get(c, :alerts, [])

    [
      %{
        category: :compliance,
        direction: :refutes,
        strength: 0.85,
        hypothesis_id: :eu_proceed,
        summary: "Compliance violations: #{length(alerts)} alert(s)"
      }
      | signals
    ]
  end

  defp add_compliance_signal(signals, %{overall_status: :compliant}) do
    [
      %{
        category: :compliance,
        direction: :supports,
        strength: 0.85,
        hypothesis_id: :eu_proceed,
        summary: "Compliant across monitored sectors"
      }
      | signals
    ]
  end

  defp add_compliance_signal(signals, _), do: signals

  defp all_inputs_empty?(eu_input) do
    [:risk_assessment, :voting_pattern, :procurement_record, :compliance_status]
    |> Enum.all?(fn key ->
      case Map.get(eu_input, key) do
        nil -> true
        empty when empty == %{} -> true
        _ -> false
      end
    end)
  end

  defp eu_verdict(%Decision{confidence: c}) when c >= 0.75, do: :proceed
  defp eu_verdict(%Decision{confidence: c}) when c >= 0.5, do: :proceed_with_conditions
  defp eu_verdict(%Decision{confidence: c}) when c >= 0.3, do: :caution
  defp eu_verdict(%Decision{}), do: :halt

  @doc "Convert finalized Decision to a legacy-compatible scorecard map."
  @spec to_scorecard(Decision.t(), eu_input()) :: map()
  def to_scorecard(%Decision{} = decision, eu_input) do
    compliance = Map.get(eu_input, :compliance_status, %{})
    alerts = Map.get(compliance, :alerts, [])

    %{
      decision_case_id: Map.get(eu_input, :decision_case_id),
      entity_id: Map.get(eu_input, :entity_id),
      overall_score: round((1.0 - decision.confidence) * 100),
      confidence: decision.confidence,
      level: risk_level_atom_for(decision.confidence),
      alert_count: length(alerts)
    }
  end

  @doc "Convert finalized Decision to a recommendation map."
  @spec to_recommendation(Decision.t()) :: map()
  def to_recommendation(%Decision{} = decision) do
    %{
      verdict: Verdicts.to_string(decision.decision),
      confidence: decision.confidence,
      eu_compliance_level: eu_compliance_level(decision.confidence),
      summary: summary_for(decision.decision, decision.confidence),
      top_drivers: Map.get(decision.explanation, :top_drivers, []),
      counter_evidence: Map.get(decision.explanation, :counter_evidence, []),
      what_would_change: Map.get(decision.explanation, :what_would_change, [])
    }
  end

  # EU uses bands 0.75/0.5/0.3 — same as Utilities default for :low/:medium,
  # but :high cutoff differs (0.3 vs 0.25). Kept adapter-local for clarity.
  defp risk_level_atom_for(c) when c >= 0.75, do: :low
  defp risk_level_atom_for(c) when c >= 0.5, do: :medium
  defp risk_level_atom_for(c) when c >= 0.3, do: :high
  defp risk_level_atom_for(_), do: :critical

  defp eu_compliance_level(c) when c >= 0.75, do: "compliant"
  defp eu_compliance_level(c) when c >= 0.5, do: "mostly_compliant"
  defp eu_compliance_level(c) when c >= 0.3, do: "concerns_raised"
  defp eu_compliance_level(_), do: "non_compliant"

  defp summary_for(:proceed, c), do: "EU compliant — proceed (confidence #{Utilities.percent(c)}%)."

  defp summary_for(:proceed_with_conditions, c),
    do: "Proceed with EU compliance conditions (confidence #{Utilities.percent(c)}%)."

  defp summary_for(:caution, c), do: "EU compliance concerns — caution (confidence #{Utilities.percent(c)}%)."
  defp summary_for(:halt, c), do: "EU non-compliant — halt (confidence #{Utilities.percent(c)}%)."

  defp summary_for(:insufficient_input, _),
    do: "Insufficient EU input — supply at least one of risk/voting/procurement/compliance output."

  defp summary_for(:halt_due_to_error, _), do: "Pipeline error."
  defp summary_for(other, _), do: "Verdict: #{inspect(other)}"
end
