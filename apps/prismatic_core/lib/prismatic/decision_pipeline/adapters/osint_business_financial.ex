defmodule Prismatic.DecisionPipeline.Adapters.OsintBusinessFinancial do
  @moduledoc """
  Adapter mapping OSINT business/financial intelligence onto the canonical
  decision pipeline.

  ## Design constraint

  This adapter does NOT call into `prismatic_osint_business_financial` —
  doing so would create a reverse dependency from the foundational
  `prismatic_core` to a downstream app. Callers run their OSINT modules
  (RiskAssessor, SanctionsScreener, OwnershipAnalyzer) themselves and
  hand the resulting maps to `score_via_pipeline/1` for unified scoring.

  ## Input shape

      %{
        domain: :osint_business_financial,
        company_profile: map(),
        risk_assessment: %{                # output of AdvancedRiskAssessor.assess/2
          overall_score: 0.0..1.0,
          level: atom(),
          dimensions: %{
            sanctions: %{score: 0.0..1.0},
            jurisdiction: %{score: 0.0..1.0},
            ownership: %{score: 0.0..1.0},
            financial: %{score: 0.0..1.0},
            pep: %{score: 0.0..1.0},
            adverse_media: %{score: 0.0..1.0},
            aml_cft: %{score: 0.0..1.0}
          }
        },
        sanctions_result: %{               # output of SanctionsScreener.screen_entity/1
          match: boolean(),                # auto-reportable hit, NOT "anything found"
          review_required: boolean(),      # candidate below the bar; not a clean screen
          candidates: non_neg_integer(),
          confidence: :high | :medium | :low,
          screened_lists: [atom()]
        },
        ownership_chain: nil | %{          # output of OwnershipAnalyzer (optional)
          ultimate_owners: [map()],
          max_depth: pos_integer()
        }
      }

  ## Output shape

      %{
        decision: Prismatic.Decision.t(),
        scorecard: %{
          decision_case_id: String.t() | nil,
          overall_score: 0..100,            # higher = riskier (inverse of confidence)
          confidence: 0.0..1.0,
          level: :low | :medium | :high | :critical,
          top_drivers: [String.t()],
          flags: [String.t()]
        },
        recommendation: %{
          verdict: String.t(),
          confidence: 0.0..1.0,
          risk_level: String.t(),
          summary: String.t()
        }
      }
  """

  alias Prismatic.Decision
  alias Prismatic.DecisionPipeline.{Utilities, Verdicts}

  @typedoc "OSINT-shaped input as accepted by `score_via_pipeline/1`."
  @type osint_input :: %{
          required(:risk_assessment) => map(),
          required(:sanctions_result) => map(),
          optional(:ownership_chain) => map() | nil,
          optional(:company_profile) => map(),
          optional(:decision_case_id) => String.t()
        }

  @typedoc "OSINT result wrapping a Decision plus legacy-compatible scorecard + recommendation."
  @type osint_result :: %{
          decision: Decision.t(),
          scorecard: map(),
          recommendation: map()
        }

  @doc """
  Run an OSINT-shaped input through the canonical pipeline.
  """
  @spec score_via_pipeline(osint_input(), keyword()) ::
          {:ok, osint_result()} | {:error, Decision.t()}
  def score_via_pipeline(osint_input, opts \\ []) when is_map(osint_input) do
    pipeline_input = to_pipeline_input(osint_input)

    pipeline_opts =
      opts
      |> Keyword.put_new(:source, :osint_business_financial_adapter)
      |> Keyword.put_new(:verdict_fn, &osint_verdict/1)

    case Prismatic.DecisionPipeline.run(pipeline_input, pipeline_opts) do
      {:ok, decision} ->
        {:ok,
         %{
           decision: decision,
           scorecard: to_scorecard(decision, osint_input),
           recommendation: to_recommendation(decision)
         }}

      {:error, decision} ->
        {:error, decision}
    end
  end

  @doc """
  Translate OSINT input into the canonical pipeline input shape.
  """
  @spec to_pipeline_input(osint_input()) :: map()
  def to_pipeline_input(osint_input) do
    risk = Map.get(osint_input, :risk_assessment, %{})
    sanctions = Map.get(osint_input, :sanctions_result, %{})
    ownership = Map.get(osint_input, :ownership_chain)

    %{
      domain: :osint_business_financial,
      evidence: [risk, sanctions] |> Enum.reject(&(&1 == %{})),
      signals: build_signals(risk, sanctions, ownership),
      hypotheses: default_hypotheses(),
      weights: default_weights(),
      context: %{
        decision_case_id: Map.get(osint_input, :decision_case_id),
        company_name: get_in(osint_input, [:company_profile, :company_name])
      },
      priors: %{proceed: 0.6}
    }
  end

  @doc "Build canonical signals from OSINT module outputs."
  @spec build_signals(map(), map(), map() | nil) :: [map()]
  def build_signals(risk, sanctions, ownership) do
    []
    |> add_sanctions_signal(sanctions)
    |> add_dimension_signals(risk)
    |> add_ownership_signal(ownership)
    |> Enum.reverse()
  end

  defp add_sanctions_signal(signals, %{match: true} = sanctions) do
    [
      %{
        category: :sanctions,
        direction: :refutes,
        strength: Utilities.confidence_label_to_strength(Map.get(sanctions, :confidence, :medium)),
        hypothesis_id: :proceed,
        summary: "Sanctions match across #{length(Map.get(sanctions, :screened_lists, []))} list(s)"
      }
      | signals
    ]
  end

  # An incomplete screen does not support proceeding.
  #
  # This clause used to match %{match: false} outright and emit "No sanctions
  # match" at strength 0.7 supporting :proceed. SanctionsScreener reports
  # match: false both when the lists were checked and came back clean AND when a
  # list could not be reached at all, so a screening outage was feeding a
  # positive proceed signal into the decision. It now refutes instead, and names
  # the lists that did not answer.
  defp add_sanctions_signal(signals, %{match: false, complete: false} = sanctions) do
    failed = Map.get(sanctions, :failed_lists, [])

    [
      %{
        category: :sanctions,
        direction: :refutes,
        strength: 0.6,
        hypothesis_id: :proceed,
        summary:
          "Sanctions screening INCOMPLETE — no answer from: #{Enum.join(failed, ", ")}. " <>
            "Absence of a match here is not evidence of absence."
      }
      | signals
    ]
  end

  # A candidate nobody graded as a match is not a clean screen either.
  #
  # SanctionsScreener now separates "auto-reportable" (match) from "a candidate
  # surfaced that a person must judge" (review_required). Without this clause the
  # next one would treat the second case as clean and emit a proceed signal,
  # which is the same defect as the incomplete-screen case above, one band lower:
  # a transliteration variant or partial name sitting at 0.82..0.90 would be
  # silently read as "not sanctioned".
  #
  # It refutes rather than supports, but more weakly than a real match — the
  # candidate may well be someone else, and that is precisely why a person has
  # to look rather than the pipeline deciding either way.
  defp add_sanctions_signal(signals, %{match: false, review_required: true} = sanctions) do
    [
      %{
        category: :sanctions,
        direction: :refutes,
        strength: 0.5,
        hypothesis_id: :proceed,
        summary:
          "Sanctions screening returned #{Map.get(sanctions, :candidates, 0)} candidate(s) " <>
            "below the auto-report bar. Human review required — this is not a clean screen."
      }
      | signals
    ]
  end

  defp add_sanctions_signal(signals, %{match: false}) do
    [
      %{
        category: :sanctions,
        direction: :supports,
        strength: 0.7,
        hypothesis_id: :proceed,
        summary: "No sanctions match"
      }
      | signals
    ]
  end

  defp add_sanctions_signal(signals, _), do: signals

  defp add_dimension_signals(signals, %{dimensions: dimensions}) when is_map(dimensions) do
    Enum.reduce(dimensions, signals, fn {dim, %{score: score}}, acc when is_number(score) ->
      direction = if score >= 0.5, do: :refutes, else: :supports

      [
        %{
          category: dim,
          direction: direction,
          strength: Utilities.clamp01(score),
          hypothesis_id: :proceed,
          summary: "#{dim} dimension score: #{Float.round(score * 1.0, 2)}"
        }
        | acc
      ]
    end)
  end

  defp add_dimension_signals(signals, _), do: signals

  defp add_ownership_signal(signals, nil), do: signals

  defp add_ownership_signal(signals, %{ultimate_owners: []}) do
    [
      %{
        category: :ownership,
        direction: :refutes,
        strength: 0.5,
        hypothesis_id: :proceed,
        summary: "No ultimate beneficial owner data available"
      }
      | signals
    ]
  end

  defp add_ownership_signal(signals, %{ultimate_owners: owners}) when is_list(owners) do
    [
      %{
        category: :ownership,
        direction: :supports,
        strength: 0.6,
        hypothesis_id: :proceed,
        summary: "#{length(owners)} ultimate beneficial owner(s) identified"
      }
      | signals
    ]
  end

  defp add_ownership_signal(signals, _), do: signals

  @doc "Convert finalized Decision to a legacy-compatible scorecard map."
  @spec to_scorecard(Decision.t(), osint_input()) :: map()
  def to_scorecard(%Decision{} = decision, osint_input) do
    risk = Map.get(osint_input, :risk_assessment, %{})

    %{
      decision_case_id: Map.get(osint_input, :decision_case_id),
      overall_score: round((1.0 - decision.confidence) * 100),
      confidence: decision.confidence,
      level: risk_level_atom_for(decision.confidence),
      top_drivers: Map.get(decision.explanation, :top_drivers, []),
      flags: Map.get(risk, :flags, []) |> Enum.map(&format_flag/1)
    }
  end

  @doc "Convert finalized Decision to a legacy-compatible recommendation map."
  @spec to_recommendation(Decision.t()) :: map()
  def to_recommendation(%Decision{} = decision) do
    %{
      verdict: Verdicts.to_string(decision.decision),
      confidence: decision.confidence,
      risk_level: risk_level_for(decision.confidence),
      summary: summary_for(decision.decision, decision.confidence),
      top_drivers: Map.get(decision.explanation, :top_drivers, []),
      counter_evidence: Map.get(decision.explanation, :counter_evidence, []),
      what_would_change: Map.get(decision.explanation, :what_would_change, [])
    }
  end

  defp default_hypotheses do
    [%{id: :proceed, label: "Safe to engage with entity", prior: 0.55}]
  end

  defp default_weights do
    %{
      sanctions: 0.30,
      jurisdiction: 0.15,
      ownership: 0.15,
      financial: 0.10,
      pep: 0.10,
      adverse_media: 0.10,
      aml_cft: 0.10
    }
  end

  defp osint_verdict(%Decision{confidence: c}) when c >= 0.7, do: :proceed
  defp osint_verdict(%Decision{confidence: c}) when c >= 0.5, do: :proceed_with_conditions
  defp osint_verdict(%Decision{confidence: c}) when c >= 0.3, do: :caution
  defp osint_verdict(%Decision{}), do: :halt

  # OSINT BF uses bands 0.7/0.5/0.3 (NOT the Utilities default 0.75/0.5/0.25),
  # so risk_level_for/risk_level_atom_for stay adapter-local.
  defp risk_level_for(c) when c >= 0.7, do: "low"
  defp risk_level_for(c) when c >= 0.5, do: "medium"
  defp risk_level_for(c) when c >= 0.3, do: "high"
  defp risk_level_for(_), do: "critical"

  defp risk_level_atom_for(c) when c >= 0.7, do: :low
  defp risk_level_atom_for(c) when c >= 0.5, do: :medium
  defp risk_level_atom_for(c) when c >= 0.3, do: :high
  defp risk_level_atom_for(_), do: :critical

  defp summary_for(:proceed, c), do: "Proceed — confidence #{Utilities.percent(c)}%."
  defp summary_for(:proceed_with_conditions, c), do: "Proceed with conditions — confidence #{Utilities.percent(c)}%."
  defp summary_for(:caution, c), do: "Caution — confidence #{Utilities.percent(c)}%."
  defp summary_for(:halt, c), do: "Halt — confidence #{Utilities.percent(c)}%."
  defp summary_for(:insufficient_input, _), do: "Insufficient input — supply OSINT outputs."
  defp summary_for(:halt_due_to_error, _), do: "Halt — pipeline error."
  defp summary_for(other, _), do: "Verdict: #{inspect(other)}"

  defp format_flag(%{code: code} = flag) do
    severity = Map.get(flag, :severity, :info)
    "[#{severity}] #{code}"
  end

  defp format_flag(other), do: inspect(other)
end
