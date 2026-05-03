defmodule Prismatic.DecisionPipeline.Adapters.Bifurcation do
  @moduledoc """
  Adapter mapping `prismatic_bifurcation` decision-integrity outputs onto
  the canonical decision pipeline.

  ## Design constraint

  This adapter does NOT call into `prismatic_bifurcation` — that would
  create a reverse dependency from foundational `prismatic_core`. Callers
  run trajectory/stability/scenario/complexity analysis themselves and
  hand the resulting maps to `score_via_pipeline/1`.

  ## Input shape

      %{
        domain: :bifurcation,
        trajectory_analysis: %{                # output of Decision.analyze_trajectory/2
          trajectory_coherence: 0.0..1.0,
          decision_confidence_trend: :increasing | :decreasing | :stable | :volatile,
          branching_intensity: 0.0..1.0,
          critical_decisions: [map()],
          future_uncertainty: 0.0..1.0
        } | nil,
        stability_analysis: %{                 # output of State.analyze_stability/1
          is_stable: boolean(),
          stability_margin: 0.0..1.0,
          eigenvalues: list(),
          dominant_eigenvalue: any()
        } | nil,
        branching_scenarios: [%{               # output of Decision.branching_scenarios/2
          scenario_id: String.t(),
          probability: 0.0..1.0,
          uncertainty: 0.0..1.0
        }] | nil,
        complexity_metrics: %{                 # output of Decision.complexity_metrics/2
          option_count: non_neg_integer(),
          information_entropy: float(),
          overall_complexity: 0.0..1.0
        } | nil,
        envelope: map() | nil                  # optional DecisionEnvelope passthrough
      }

  ## Output shape

      %{
        decision: Prismatic.Decision.t(),
        stability_report: %{
          is_stable: boolean(),
          stability_margin: 0.0..1.0,
          near_bifurcation: boolean()
        },
        recommendation: %{
          verdict: String.t(),
          confidence: 0.0..1.0,
          stability_level: String.t(),
          summary: String.t()
        }
      }

  ## Confidence passthrough

  When the caller supplies an `:envelope` map (the bifurcation
  `DecisionEnvelope`), its `:confidence` and `:uncertainty` are recorded
  on `decision.metadata.bifurcation_envelope` for audit but the pipeline
  computes its OWN final confidence from the signals — the envelope is
  not allowed to bypass the `UncertaintyEngine` stage.
  """

  alias Prismatic.Decision
  alias Prismatic.DecisionPipeline.{Utilities, Verdicts}

  @typedoc "Bifurcation-shaped input as accepted by `score_via_pipeline/1`."
  @type bifurcation_input :: %{
          optional(:trajectory_analysis) => map() | nil,
          optional(:stability_analysis) => map() | nil,
          optional(:branching_scenarios) => [map()] | nil,
          optional(:complexity_metrics) => map() | nil,
          optional(:envelope) => map() | nil,
          optional(:decision_case_id) => String.t()
        }

  @typedoc "Bifurcation result wrapping a Decision and stability report."
  @type bifurcation_result :: %{
          decision: Decision.t(),
          stability_report: map(),
          recommendation: map()
        }

  @doc """
  Run a bifurcation-shaped input through the canonical pipeline.
  """
  @spec score_via_pipeline(bifurcation_input(), keyword()) ::
          {:ok, bifurcation_result()} | {:error, Decision.t()}
  def score_via_pipeline(bifurcation_input, opts \\ []) when is_map(bifurcation_input) do
    pipeline_input = to_pipeline_input(bifurcation_input)

    pipeline_opts =
      opts
      |> Keyword.put_new(:source, :bifurcation_adapter)
      |> Keyword.put_new(:verdict_fn, &bifurcation_verdict/1)
      |> Keyword.put_new(:metadata, envelope_metadata(bifurcation_input))

    case Prismatic.DecisionPipeline.run(pipeline_input, pipeline_opts) do
      {:ok, decision} ->
        {:ok,
         %{
           decision: decision,
           stability_report: stability_report(bifurcation_input),
           recommendation: to_recommendation(decision, bifurcation_input)
         }}

      {:error, decision} ->
        {:error, decision}
    end
  end

  @doc """
  Translate bifurcation input into the canonical pipeline input shape.
  """
  @spec to_pipeline_input(bifurcation_input()) :: map()
  def to_pipeline_input(bifurcation_input) do
    trajectory = Map.get(bifurcation_input, :trajectory_analysis)
    stability = Map.get(bifurcation_input, :stability_analysis)
    scenarios = Map.get(bifurcation_input, :branching_scenarios)
    complexity = Map.get(bifurcation_input, :complexity_metrics)

    %{
      domain: :bifurcation,
      evidence: [trajectory, stability, complexity] |> Enum.reject(&is_nil/1),
      signals: build_signals(trajectory, stability, scenarios, complexity),
      hypotheses: [%{id: :stable_path, label: "Decision path is stable", prior: 0.5}],
      weights: %{
        stability: 0.30,
        coherence: 0.20,
        branching: 0.15,
        divergence: 0.15,
        complexity: 0.20
      },
      context: %{
        decision_case_id: Map.get(bifurcation_input, :decision_case_id),
        confidence_trend: trajectory && Map.get(trajectory, :decision_confidence_trend)
      },
      priors: %{stable_path: 0.55}
    }
  end

  @doc "Build canonical signals from bifurcation analysis outputs."
  @spec build_signals(map() | nil, map() | nil, [map()] | nil, map() | nil) :: [map()]
  def build_signals(trajectory, stability, scenarios, complexity) do
    []
    |> add_stability_signal(stability)
    |> add_coherence_signal(trajectory)
    |> add_branching_signal(trajectory)
    |> add_divergence_signal(scenarios)
    |> add_complexity_signal(complexity)
    |> Enum.reverse()
  end

  defp add_stability_signal(signals, nil), do: signals

  defp add_stability_signal(signals, %{is_stable: true} = s) do
    margin = Map.get(s, :stability_margin, 0.5)

    [
      %{
        category: :stability,
        direction: :supports,
        strength: Utilities.clamp01(margin),
        hypothesis_id: :stable_path,
        summary: "System is stable (margin #{Float.round(margin * 1.0, 2)})"
      }
      | signals
    ]
  end

  defp add_stability_signal(signals, %{is_stable: false} = s) do
    margin = Map.get(s, :stability_margin, 0.0)

    [
      %{
        category: :stability,
        direction: :refutes,
        strength: Utilities.clamp01(1.0 - margin),
        hypothesis_id: :stable_path,
        summary: "System unstable — margin #{Float.round(margin * 1.0, 2)}"
      }
      | signals
    ]
  end

  defp add_stability_signal(signals, _), do: signals

  defp add_coherence_signal(signals, nil), do: signals

  defp add_coherence_signal(signals, %{trajectory_coherence: c}) when is_number(c) do
    direction = if c >= 0.6, do: :supports, else: :refutes
    strength = if direction == :supports, do: Utilities.clamp01(c), else: Utilities.clamp01(1.0 - c)

    [
      %{
        category: :coherence,
        direction: direction,
        strength: strength,
        hypothesis_id: :stable_path,
        summary: "Trajectory coherence: #{Float.round(c * 1.0, 2)}"
      }
      | signals
    ]
  end

  defp add_coherence_signal(signals, _), do: signals

  defp add_branching_signal(signals, nil), do: signals

  defp add_branching_signal(signals, %{branching_intensity: b}) when is_number(b) do
    direction = if b >= 0.5, do: :refutes, else: :supports
    strength = if direction == :refutes, do: Utilities.clamp01(b), else: Utilities.clamp01(1.0 - b)

    [
      %{
        category: :branching,
        direction: direction,
        strength: strength,
        hypothesis_id: :stable_path,
        summary: "Branching intensity: #{Float.round(b * 1.0, 2)}"
      }
      | signals
    ]
  end

  defp add_branching_signal(signals, _), do: signals

  defp add_divergence_signal(signals, nil), do: signals
  defp add_divergence_signal(signals, []), do: signals

  defp add_divergence_signal(signals, scenarios) when is_list(scenarios) do
    uncertainties = Enum.map(scenarios, &Map.get(&1, :uncertainty, 0.0))
    max_unc = Enum.max(uncertainties, fn -> 0.0 end)

    [
      %{
        category: :divergence,
        direction: :refutes,
        strength: Utilities.clamp01(max_unc),
        hypothesis_id: :stable_path,
        summary: "#{length(scenarios)} scenarios, max uncertainty #{Float.round(max_unc * 1.0, 2)}"
      }
      | signals
    ]
  end

  defp add_complexity_signal(signals, nil), do: signals

  defp add_complexity_signal(signals, %{overall_complexity: c}) when is_number(c) do
    direction = if c >= 0.5, do: :refutes, else: :supports
    strength = if direction == :refutes, do: Utilities.clamp01(c), else: Utilities.clamp01(1.0 - c)

    [
      %{
        category: :complexity,
        direction: direction,
        strength: strength,
        hypothesis_id: :stable_path,
        summary: "Decision complexity: #{Float.round(c * 1.0, 2)}"
      }
      | signals
    ]
  end

  defp add_complexity_signal(signals, _), do: signals

  defp envelope_metadata(%{envelope: %{} = envelope}) do
    %{
      bifurcation_envelope: %{
        confidence: Map.get(envelope, :confidence),
        uncertainty: Map.get(envelope, :uncertainty),
        uncertainty_sources: Map.get(envelope, :uncertainty_sources, [])
      }
    }
  end

  defp envelope_metadata(_), do: %{}

  defp stability_report(bifurcation_input) do
    stability = Map.get(bifurcation_input, :stability_analysis, %{})

    %{
      is_stable: Map.get(stability, :is_stable, true),
      stability_margin: Map.get(stability, :stability_margin, 1.0),
      near_bifurcation: Map.get(stability, :stability_margin, 1.0) < 0.15
    }
  end

  defp bifurcation_verdict(%Decision{confidence: c}) when c >= 0.75, do: :proceed
  defp bifurcation_verdict(%Decision{confidence: c}) when c >= 0.5, do: :proceed_with_conditions
  defp bifurcation_verdict(%Decision{confidence: c}) when c >= 0.3, do: :escalate
  defp bifurcation_verdict(%Decision{}), do: :halt

  defp to_recommendation(%Decision{} = decision, bifurcation_input) do
    %{
      verdict: Verdicts.to_string(decision.decision),
      confidence: decision.confidence,
      stability_level: stability_level(bifurcation_input),
      summary: summary_for(decision.decision, decision.confidence),
      top_drivers: Map.get(decision.explanation, :top_drivers, []),
      counter_evidence: Map.get(decision.explanation, :counter_evidence, []),
      what_would_change: Map.get(decision.explanation, :what_would_change, [])
    }
  end

  defp stability_level(bifurcation_input) do
    case Map.get(bifurcation_input, :stability_analysis) do
      %{is_stable: true, stability_margin: m} when is_number(m) and m >= 0.3 -> "stable"
      %{is_stable: true} -> "marginal"
      %{is_stable: false} -> "unstable"
      _ -> "unknown"
    end
  end

  defp summary_for(:proceed, c), do: "Stable path — proceed (confidence #{Utilities.percent(c)}%)."
  defp summary_for(:proceed_with_conditions, c), do: "Proceed with conditions — confidence #{Utilities.percent(c)}%."
  defp summary_for(:escalate, c), do: "Near bifurcation — escalate review (confidence #{Utilities.percent(c)}%)."
  defp summary_for(:halt, c), do: "Unstable — halt (confidence #{Utilities.percent(c)}%)."
  defp summary_for(:insufficient_input, _), do: "Insufficient analysis output."
  defp summary_for(:halt_due_to_error, _), do: "Pipeline error."
  defp summary_for(other, _), do: "Verdict: #{inspect(other)}"
end
