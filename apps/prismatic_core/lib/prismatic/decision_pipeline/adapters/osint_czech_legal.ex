defmodule Prismatic.DecisionPipeline.Adapters.OsintCzechLegal do
  @moduledoc """
  Adapter mapping Czech jurisdictional OSINT outputs (ARES, Justice.cz,
  ISIR, executor records) onto the canonical decision pipeline.

  The recommendation summary is emitted in Czech and English, since the
  output is read by Czech legal practitioners. Technical identifiers, atoms,
  and signal categories remain English.

  ## Design constraint

  This adapter does NOT call into `prismatic_osint_czech_legal`. Callers
  run `RiskAssessment.calculate/1`, `Correlation.correlate_all/1`, and
  any source-specific lookups themselves and hand the resulting maps to
  `score_via_pipeline/1`.

  ## Input shape

      %{
        domain: :osint_czech_legal,
        ico: String.t(),                    # Czech IČO
        ares_record: %{status: String.t()} | nil,
        court_cases: [map()] | nil,
        isir_records: [map()] | nil,        # insolvency proceedings
        executor_records: [map()] | nil,    # execution proceedings
        risk_assessment: %{                 # output of RiskAssessment.calculate/1
          score: 0.0..1.0,
          level: :minimal | :low | :medium | :high | :critical,
          factors: [String.t()]
        } | nil,
        decision_case_id: String.t() | nil
      }

  ## Output shape

      %{
        decision: Prismatic.Decision.t(),
        scorecard: %{
          decision_case_id: String.t() | nil,
          ico: String.t() | nil,
          overall_score: 0..100,
          confidence: 0.0..1.0,
          level: :low | :medium | :high | :critical,
          factors: [String.t()]
        },
        recommendation: %{
          verdict: String.t(),
          confidence: 0.0..1.0,
          summary: String.t()                 # CZ + EN bilingual
        }
      }
  """

  alias Prismatic.Decision
  alias Prismatic.DecisionPipeline.{Utilities, Verdicts}

  @typedoc "Czech-Legal-shaped input as accepted by `score_via_pipeline/1`."
  @type czech_input :: %{
          optional(:ico) => String.t(),
          optional(:ares_record) => map() | nil,
          optional(:court_cases) => [map()] | nil,
          optional(:isir_records) => [map()] | nil,
          optional(:executor_records) => [map()] | nil,
          optional(:risk_assessment) => map() | nil,
          optional(:decision_case_id) => String.t()
        }

  @typedoc "Czech Legal result wrapping a Decision plus scorecard + bilingual recommendation."
  @type czech_result :: %{
          decision: Decision.t(),
          scorecard: map(),
          recommendation: map()
        }

  @doc """
  Run a Czech-Legal-shaped input through the canonical pipeline.
  """
  @spec score_via_pipeline(czech_input(), keyword()) ::
          {:ok, czech_result()} | {:error, Decision.t()}
  def score_via_pipeline(czech_input, opts \\ []) when is_map(czech_input) do
    pipeline_input = to_pipeline_input(czech_input)

    pipeline_opts =
      opts
      |> Keyword.put_new(:source, :osint_czech_legal_adapter)
      |> Keyword.put_new(:verdict_fn, &czech_verdict/1)

    case Prismatic.DecisionPipeline.run(pipeline_input, pipeline_opts) do
      {:ok, decision} ->
        {:ok,
         %{
           decision: decision,
           scorecard: to_scorecard(decision, czech_input),
           recommendation: to_recommendation(decision)
         }}

      {:error, decision} ->
        {:error, decision}
    end
  end

  @doc """
  Translate Czech-Legal input into the canonical pipeline input shape.
  """
  @spec to_pipeline_input(czech_input()) :: map()
  def to_pipeline_input(czech_input) do
    risk = Map.get(czech_input, :risk_assessment, %{})

    %{
      domain: :osint_czech_legal,
      evidence: collected_evidence(czech_input),
      signals: build_signals(czech_input, risk),
      hypotheses: [%{id: :czech_legal_proceed, label: "Proceed — Czech legal risk acceptable", prior: 0.55}],
      weights: %{
        status: 0.10,
        litigation: 0.25,
        solvency: 0.30,
        tax_compliance: 0.20,
        overall_legal_risk: 0.15
      },
      context: %{
        decision_case_id: Map.get(czech_input, :decision_case_id),
        ico: Map.get(czech_input, :ico)
      },
      priors: %{czech_legal_proceed: 0.55}
    }
  end

  @doc "Build canonical signals from Czech-Legal module outputs."
  @spec build_signals(czech_input(), map()) :: [map()]
  def build_signals(czech_input, risk) do
    []
    |> add_status_signal(czech_input)
    |> add_litigation_signal(czech_input)
    |> add_isir_signal(czech_input, risk)
    |> add_executor_signal(czech_input)
    |> add_overall_risk_signal(risk)
    |> Enum.reverse()
  end

  defp add_status_signal(signals, czech_input) do
    case get_in(czech_input, [:ares_record, :status]) do
      "active" ->
        [
          %{
            category: :status,
            direction: :supports,
            strength: 0.4,
            hypothesis_id: :czech_legal_proceed,
            summary: "Active in ARES (Czech Commercial Register)"
          }
          | signals
        ]

      status when is_binary(status) ->
        [
          %{
            category: :status,
            direction: :refutes,
            strength: 0.6,
            hypothesis_id: :czech_legal_proceed,
            summary: "ARES status: #{status}"
          }
          | signals
        ]

      _ ->
        signals
    end
  end

  defp add_litigation_signal(signals, %{court_cases: cases}) when is_list(cases) and length(cases) >= 3 do
    [
      %{
        category: :litigation,
        direction: :refutes,
        strength: 0.6,
        hypothesis_id: :czech_legal_proceed,
        summary: "Multiple active court cases (#{length(cases)})"
      }
      | signals
    ]
  end

  defp add_litigation_signal(signals, %{court_cases: cases}) when is_list(cases) and length(cases) > 0 do
    [
      %{
        category: :litigation,
        direction: :refutes,
        strength: 0.3,
        hypothesis_id: :czech_legal_proceed,
        summary: "#{length(cases)} court case(s) on record"
      }
      | signals
    ]
  end

  defp add_litigation_signal(signals, %{court_cases: []}) do
    [
      %{
        category: :litigation,
        direction: :supports,
        strength: 0.5,
        hypothesis_id: :czech_legal_proceed,
        summary: "No court cases on record"
      }
      | signals
    ]
  end

  defp add_litigation_signal(signals, _), do: signals

  defp add_isir_signal(signals, %{isir_records: records}, _risk)
       when is_list(records) and length(records) > 0 do
    [
      %{
        category: :solvency,
        direction: :refutes,
        strength: 0.7,
        hypothesis_id: :czech_legal_proceed,
        summary: "Active insolvency proceeding (ISIR, #{length(records)} record(s))"
      }
      | signals
    ]
  end

  defp add_isir_signal(signals, _, %{level: :critical}) do
    [
      %{
        category: :solvency,
        direction: :refutes,
        strength: 0.8,
        hypothesis_id: :czech_legal_proceed,
        summary: "Critical solvency risk (per RiskAssessment)"
      }
      | signals
    ]
  end

  defp add_isir_signal(signals, _, %{level: :high}) do
    [
      %{
        category: :solvency,
        direction: :refutes,
        strength: 0.6,
        hypothesis_id: :czech_legal_proceed,
        summary: "High solvency risk (per RiskAssessment)"
      }
      | signals
    ]
  end

  defp add_isir_signal(signals, _, _), do: signals

  defp add_executor_signal(signals, %{executor_records: records})
       when is_list(records) and length(records) > 0 do
    [
      %{
        category: :tax_compliance,
        direction: :refutes,
        strength: 0.5,
        hypothesis_id: :czech_legal_proceed,
        summary: "Execution proceedings active (#{length(records)})"
      }
      | signals
    ]
  end

  defp add_executor_signal(signals, _), do: signals

  defp add_overall_risk_signal(signals, %{score: score}) when is_number(score) and score >= 0.7 do
    [
      %{
        category: :overall_legal_risk,
        direction: :refutes,
        strength: Utilities.clamp01(score),
        hypothesis_id: :czech_legal_proceed,
        summary: "Aggregated Czech legal risk: #{Float.round(score * 1.0, 2)}"
      }
      | signals
    ]
  end

  defp add_overall_risk_signal(signals, %{score: score}) when is_number(score) and score < 0.3 do
    [
      %{
        category: :overall_legal_risk,
        direction: :supports,
        strength: Utilities.clamp01(1.0 - score),
        hypothesis_id: :czech_legal_proceed,
        summary: "Low aggregated Czech legal risk: #{Float.round(score * 1.0, 2)}"
      }
      | signals
    ]
  end

  defp add_overall_risk_signal(signals, _), do: signals

  defp collected_evidence(czech_input) do
    [
      Map.get(czech_input, :ares_record),
      Map.get(czech_input, :risk_assessment)
    ]
    |> Enum.reject(&is_nil/1)
    |> Enum.reject(&(&1 == %{}))
  end

  defp czech_verdict(%Decision{confidence: c}) when c >= 0.7, do: :proceed
  defp czech_verdict(%Decision{confidence: c}) when c >= 0.4, do: :caution
  defp czech_verdict(%Decision{}), do: :halt

  @doc "Convert finalized Decision to a legacy-compatible scorecard map."
  @spec to_scorecard(Decision.t(), czech_input()) :: map()
  def to_scorecard(%Decision{} = decision, czech_input) do
    risk = Map.get(czech_input, :risk_assessment, %{})

    %{
      decision_case_id: Map.get(czech_input, :decision_case_id),
      ico: Map.get(czech_input, :ico),
      overall_score: round((1.0 - decision.confidence) * 100),
      confidence: decision.confidence,
      level: risk_level_atom_for(decision.confidence),
      factors: Map.get(risk, :factors, [])
    }
  end

  @doc "Convert finalized Decision to a CZ+EN bilingual recommendation map."
  @spec to_recommendation(Decision.t()) :: map()
  def to_recommendation(%Decision{} = decision) do
    %{
      verdict: Verdicts.to_string(decision.decision),
      confidence: decision.confidence,
      summary: bilingual_summary(decision.decision, decision.confidence),
      top_drivers: Map.get(decision.explanation, :top_drivers, []),
      counter_evidence: Map.get(decision.explanation, :counter_evidence, []),
      what_would_change: Map.get(decision.explanation, :what_would_change, [])
    }
  end

  # Czech Legal uses bands 0.7/0.4/0.2 (NOT the Utilities default 0.75/0.5/0.25),
  # so risk_level_atom_for stays adapter-local.
  defp risk_level_atom_for(c) when c >= 0.7, do: :low
  defp risk_level_atom_for(c) when c >= 0.4, do: :medium
  defp risk_level_atom_for(c) when c >= 0.2, do: :high
  defp risk_level_atom_for(_), do: :critical

  defp bilingual_summary(:proceed, c) do
    "Pokračuj — právní riziko v ČR je přijatelné (#{Utilities.percent(c)}%). " <>
      "Proceed — Czech legal risk is acceptable (#{Utilities.percent(c)}%)."
  end

  defp bilingual_summary(:caution, c) do
    "Pozor — v ČR byly zjištěny právní problémy (#{Utilities.percent(c)}%). " <>
      "Caution — Czech legal issues detected (#{Utilities.percent(c)}%)."
  end

  defp bilingual_summary(:halt, c) do
    "Stop — kritické právní riziko v ČR (#{Utilities.percent(c)}%). " <>
      "Halt — critical Czech legal risk (#{Utilities.percent(c)}%)."
  end

  defp bilingual_summary(:insufficient_input, _) do
    "Nedostatek vstupních dat — doplň ARES/ISIR/soudní rejstřík. " <>
      "Insufficient input — supply ARES/ISIR/court registry data."
  end

  defp bilingual_summary(:halt_due_to_error, _) do
    "Stop — chyba v rozhodovacím pipeline. " <>
      "Halt — pipeline error."
  end

  defp bilingual_summary(other, _), do: "Verdict: #{inspect(other)}"
end
