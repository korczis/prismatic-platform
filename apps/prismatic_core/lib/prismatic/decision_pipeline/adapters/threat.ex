defmodule Prismatic.DecisionPipeline.Adapters.Threat do
  @moduledoc """
  Adapter mapping threat-detection findings onto the canonical decision
  pipeline.

  Wraps the output of `PrismaticDetectionEngine.analyze_findings/2`
  (which returns `%{findings, patterns, threats: %{overall_risk, factors,
  level}, correlations, quality, overall_confidence}`) and converts each
  finding into a canonical signal.

  ## Design constraint

  This adapter does NOT call into `prismatic_detection_engine` — that
  would create a reverse dependency from the foundational
  `prismatic_core` to a downstream app. Callers run the detection engine
  themselves and hand the resulting findings list to
  `score_via_pipeline/1`.

  ## Input shape

      %{
        domain: :threat,
        findings: [                       # list returned by analyze_findings/2
          %{
            source: atom(),               # :email_intel, :social_intel, etc.
            data: map(),
            confidence: 0.0..1.0,
            timestamp: DateTime.t() | nil,
            metadata: map() | nil
          }
        ],
        identifier: String.t() | nil,
        identifier_type: atom() | nil,
        analysis_depth: :standard | :deep
      }

  ## Output shape

      %{
        decision: Prismatic.Decision.t(),
        threat_summary: %{
          identifier: String.t() | nil,
          threat_level: :low | :medium | :high,
          overall_risk: 0.0..1.0,         # = 1.0 - confidence (inverse)
          factors: [String.t()],
          finding_count: non_neg_integer()
        },
        recommendation: %{
          verdict: String.t(),
          confidence: 0.0..1.0,
          threat_level: String.t(),
          summary: String.t()
        }
      }

  ## Verdict mapping

  Per the detection engine's existing semantics:
    - confidence >= 0.7 → :proceed (low threat)
    - 0.4 <= confidence < 0.7 → :proceed_with_conditions (medium)
    - confidence < 0.4 → :halt (high threat)

  Note: this is INVERSE to the DD adapter — for threat analysis, HIGH
  pipeline confidence means LOW threat (caller is "safe").
  """

  alias Prismatic.Decision
  alias Prismatic.DecisionPipeline.{Utilities, Verdicts}

  @typedoc "Threat-shaped input as accepted by `score_via_pipeline/1`."
  @type threat_input :: %{
          required(:findings) => [map()],
          optional(:identifier) => String.t(),
          optional(:identifier_type) => atom(),
          optional(:analysis_depth) => :standard | :deep
        }

  @typedoc "Threat result wrapping a Decision and a legacy-compatible threat summary."
  @type threat_result :: %{
          decision: Decision.t(),
          threat_summary: map(),
          recommendation: map()
        }

  @doc """
  Run a threat-shaped input through the canonical pipeline.
  """
  @spec score_via_pipeline(threat_input(), keyword()) ::
          {:ok, threat_result()} | {:error, Decision.t()}
  def score_via_pipeline(threat_input, opts \\ []) when is_map(threat_input) do
    pipeline_input = to_pipeline_input(threat_input)

    pipeline_opts =
      opts
      |> Keyword.put_new(:source, :threat_adapter)
      |> Keyword.put_new(:verdict_fn, &threat_verdict/1)

    case Prismatic.DecisionPipeline.run(pipeline_input, pipeline_opts) do
      {:ok, decision} ->
        {:ok,
         %{
           decision: decision,
           threat_summary: to_threat_summary(decision, threat_input),
           recommendation: to_recommendation(decision)
         }}

      {:error, decision} ->
        {:error, decision}
    end
  end

  @doc """
  Translate threat input into the canonical pipeline input shape.
  """
  @spec to_pipeline_input(threat_input()) :: map()
  def to_pipeline_input(threat_input) do
    findings = Map.get(threat_input, :findings, [])

    %{
      domain: :threat,
      evidence: findings,
      signals: Enum.map(findings, &finding_to_signal/1),
      hypotheses: default_hypotheses(),
      weights: default_weights(),
      context: %{
        identifier: Map.get(threat_input, :identifier),
        identifier_type: Map.get(threat_input, :identifier_type),
        analysis_depth: Map.get(threat_input, :analysis_depth, :standard)
      },
      priors: %{safe: 0.6}
    }
  end

  @doc """
  Convert a single finding to a canonical signal.
  """
  @spec finding_to_signal(map()) :: map()
  def finding_to_signal(%{} = finding) do
    source = Map.get(finding, :source, :unknown)
    data = Map.get(finding, :data, %{})

    %{
      category: source_to_category(source),
      direction: direction_for(source, data),
      strength: Utilities.clamp01(Map.get(finding, :confidence, 0.5)),
      hypothesis_id: :safe,
      summary: format_finding_summary(source, data)
    }
  end

  @doc "Convert finalized Decision to a legacy-compatible threat-summary map."
  @spec to_threat_summary(Decision.t(), threat_input()) :: map()
  def to_threat_summary(%Decision{} = decision, threat_input) do
    findings = Map.get(threat_input, :findings, [])

    %{
      identifier: Map.get(threat_input, :identifier),
      identifier_type: Map.get(threat_input, :identifier_type),
      threat_level: threat_level(decision.confidence),
      overall_risk: Utilities.clamp01(1.0 - decision.confidence),
      factors: Map.get(decision.explanation, :top_drivers, []),
      finding_count: length(findings)
    }
  end

  @doc "Convert finalized Decision to a legacy-compatible recommendation map."
  @spec to_recommendation(Decision.t()) :: map()
  def to_recommendation(%Decision{} = decision) do
    level = threat_level(decision.confidence)

    %{
      verdict: Verdicts.to_string(decision.decision),
      confidence: decision.confidence,
      threat_level: Atom.to_string(level),
      summary: summary_for(decision.decision, decision.confidence),
      top_drivers: Map.get(decision.explanation, :top_drivers, []),
      counter_evidence: Map.get(decision.explanation, :counter_evidence, []),
      what_would_change: Map.get(decision.explanation, :what_would_change, [])
    }
  end

  defp default_hypotheses do
    [%{id: :safe, label: "Target is safe to engage", prior: 0.5}]
  end

  defp default_weights do
    %{
      email_intel: 0.20,
      social_intel: 0.15,
      business_registry: 0.20,
      court_records: 0.15,
      financial_intel: 0.20,
      unknown: 0.10
    }
  end

  defp threat_verdict(%Decision{confidence: c}) when c >= 0.7, do: :proceed
  defp threat_verdict(%Decision{confidence: c}) when c >= 0.4, do: :proceed_with_conditions
  defp threat_verdict(%Decision{}), do: :halt

  defp threat_level(c) when c >= 0.7, do: :low
  defp threat_level(c) when c >= 0.4, do: :medium
  defp threat_level(_), do: :high

  defp source_to_category(source) when is_atom(source), do: source

  defp source_to_category(source) when is_binary(source) do
    case source do
      "email_intel" -> :email_intel
      "social_intel" -> :social_intel
      "business_registry" -> :business_registry
      "court_records" -> :court_records
      "financial_intel" -> :financial_intel
      _ -> :unknown
    end
  end

  defp source_to_category(_), do: :unknown

  defp direction_for(source, data) do
    cond do
      threat_indicator?(data) -> :refutes
      positive_indicator?(data) -> :supports
      true -> default_direction_for_source(source)
    end
  end

  defp threat_indicator?(%{breaches: list}) when is_list(list) and list != [], do: true
  defp threat_indicator?(%{anomaly: anomaly}) when is_binary(anomaly) and anomaly != "", do: true
  defp threat_indicator?(%{discrepancy: d}) when is_binary(d) and d != "", do: true
  defp threat_indicator?(%{sanctions_match: true}), do: true
  defp threat_indicator?(%{adverse_media: true}), do: true
  defp threat_indicator?(%{fraud_indicators: list}) when is_list(list) and list != [], do: true
  defp threat_indicator?(%{compromise_indicator: true}), do: true
  defp threat_indicator?(%{cases: list}) when is_list(list) and list != [], do: true
  defp threat_indicator?(_), do: false

  defp positive_indicator?(%{breaches: []}), do: true
  defp positive_indicator?(%{cases: []}), do: true
  defp positive_indicator?(%{profiles: list}) when is_list(list) and list != [], do: true
  defp positive_indicator?(%{verified: true}), do: true
  defp positive_indicator?(%{clean: true}), do: true
  defp positive_indicator?(_), do: false

  defp default_direction_for_source(:email_intel), do: :refutes
  defp default_direction_for_source(:financial_intel), do: :refutes
  defp default_direction_for_source(:business_registry), do: :supports
  defp default_direction_for_source(:court_records), do: :supports
  defp default_direction_for_source(:social_intel), do: :supports
  defp default_direction_for_source(_), do: :supports

  defp format_finding_summary(source, data) do
    base = "#{source}"

    cond do
      Map.has_key?(data, :breaches) and not Enum.empty?(data.breaches) ->
        "#{base}: #{length(data.breaches)} breach exposure(s)"

      Map.has_key?(data, :profiles) and length(Map.get(data, :profiles, [])) > 0 ->
        "#{base}: #{length(data.profiles)} profile(s) found"

      Map.has_key?(data, :anomaly) and data.anomaly != "" ->
        "#{base}: anomaly — #{data.anomaly}"

      Map.has_key?(data, :discrepancy) and data.discrepancy != "" ->
        "#{base}: discrepancy — #{data.discrepancy}"

      Map.has_key?(data, :cases) and data.cases == [] ->
        "#{base}: no adverse records"

      true ->
        base
    end
  end

  defp summary_for(:proceed, c),
    do: "Low threat — proceed (confidence #{Utilities.percent(c)}%)."

  defp summary_for(:proceed_with_conditions, c),
    do: "Medium threat — proceed with conditions (confidence #{Utilities.percent(c)}%)."

  defp summary_for(:halt, c),
    do: "High threat — halt (confidence #{Utilities.percent(c)}%)."

  defp summary_for(:insufficient_input, _),
    do: "Insufficient findings — supply detection-engine output."

  defp summary_for(:halt_due_to_error, _),
    do: "Halt — pipeline error."

  defp summary_for(other, _), do: "Verdict: #{inspect(other)}"
end
