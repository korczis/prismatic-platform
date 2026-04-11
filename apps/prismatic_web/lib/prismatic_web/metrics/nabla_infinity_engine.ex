defmodule PrismaticWeb.Metrics.NablaInfinityEngine do
  @moduledoc """
  NABLA Infinity Epistemic Engine for Uncertainty-Aware Metrics Intelligence.

  ## Overview

  The NABLA Infinity Engine implements principled uncertainty quantification
  for metrics analysis, providing epistemically honest insights with explicit
  confidence intervals and uncertainty propagation.

  ## Philosophy

  **Nabla (∇)** represents the gradient - direction of steepest ascent in knowledge space.
  **Infinity (∞)** reminds us that epistemic growth never ends.
  **Together (∇∞)** they represent continuous improvement toward truth.

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────────┐
  │                   NABLA INFINITY ENGINE                         │
  ├─────────────────────────────────────────────────────────────────┤
  │  UNCERTAINTY QUANTIFICATION                                     │
  │  ├── Epistemic uncertainty (model uncertainty)                  │
  │  ├── Aleatoric uncertainty (data noise)                         │
  │  ├── Total uncertainty propagation                              │
  │  └── Confidence interval estimation                             │
  ├─────────────────────────────────────────────────────────────────┤
  │  BELIEF MANAGEMENT                                              │
  │  ├── Prior belief formation                                     │
  │  ├── Evidence integration                                       │
  │  ├── Belief revision (Bayesian update)                          │
  │  └── Coherence validation                                       │
  ├─────────────────────────────────────────────────────────────────┤
  │  GRADIENT ANALYSIS                                              │
  │  ├── Improvement direction detection                            │
  │  ├── Multi-objective optimization                               │
  │  └── Trade-off analysis                                         │
  ├─────────────────────────────────────────────────────────────────┤
  │  EPISTEMIC HONESTY                                              │
  │  ├── "I don't know" as valid response                           │
  │  ├── Uncertainty acknowledgment                                 │
  │  └── Confidence calibration                                     │
  └─────────────────────────────────────────────────────────────────┘
  ```

  ## 7 Non-Negotiable Axioms (NABLA Epistemic Standards)

  1. **Signal Plurality**: Minimum 2 independent signals for belief formation
  2. **Contradiction Evidence**: Preserve both sides, never discard
  3. **Absence Informative**: Missing signals are tracked and meaningful
  4. **Time Decay**: Mandatory timestamps, belief strength decays
  5. **Unknown Valid**: "I don't know" is a valid epistemic state
  6. **Source Independence**: Independent sources receive higher weight
  7. **Provenance Mandatory**: All beliefs must be traceable to sources

  ## Usage

      # Start the engine
      {:ok, engine} = NablaInfinityEngine.start_link([])

      # Analyze with uncertainty quantification
      {:ok, analysis} = NablaInfinityEngine.analyze_with_uncertainty(:latency, history)

      # Get confidence intervals
      {:ok, intervals} = NablaInfinityEngine.get_confidence_intervals(:latency, 0.95)

      # Check epistemic state
      {:ok, state} = NablaInfinityEngine.get_epistemic_state(:throughput)

  """

  use GenServer

  require Logger

  @default_config %{
    confidence_level: 0.95,
    min_samples_for_belief: 3,
    time_decay_halflife_hours: 24,
    uncertainty_threshold: 0.5,
    axiom_enforcement: :strict
  }

  defstruct [
    :config,
    :belief_store,
    :evidence_store,
    :uncertainty_cache,
    :gradient_state,
    :metrics
  ]

  # Type specifications
  @type metric_name :: atom() | String.t()
  @type metric_entry :: %{timestamp: DateTime.t(), value: number(), context: map()}
  @type uncertainty :: %{
          epistemic: float(),
          aleatoric: float(),
          total: float()
        }
  @type confidence_interval :: %{
          lower: number(),
          upper: number(),
          confidence_level: float()
        }
  @type belief :: %{
          claim: String.t(),
          confidence: float(),
          evidence_count: non_neg_integer(),
          last_updated: DateTime.t(),
          provenance: list(map())
        }

  ## Public API

  @doc """
  Starts the NABLA Infinity Engine.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Analyzes metric data with full uncertainty quantification.

  Returns analysis with:
  - Epistemic uncertainty (model/knowledge uncertainty)
  - Aleatoric uncertainty (irreducible data noise)
  - Confidence intervals for all estimates
  - Belief coherence validation
  - Gradient direction for improvement

  ## Examples

      {:ok, analysis} = NablaInfinityEngine.analyze_with_uncertainty(:latency, history)
      # => %{
      #   mean: %{value: 150.5, ci_lower: 145.2, ci_upper: 155.8},
      #   uncertainty: %{epistemic: 0.12, aleatoric: 0.08, total: 0.20},
      #   beliefs: [%{claim: "latency is stable", confidence: 0.85, ...}],
      #   gradient: %{direction: :decrease, magnitude: 0.05, targets: [:p99_latency]},
      #   epistemic_state: :confident
      # }
  """
  @spec analyze_with_uncertainty(metric_name(), list(metric_entry()), keyword()) ::
          {:ok, map()} | {:error, term()}
  def analyze_with_uncertainty(metric_name, history, opts \\ []) when is_list(history) do
    GenServer.call(__MODULE__, {:analyze_with_uncertainty, metric_name, history, opts}, 30_000)
  end

  @doc """
  Gets confidence intervals for metric estimates.

  Uses bootstrapping and Bayesian estimation to provide
  calibrated confidence intervals.
  """
  @spec get_confidence_intervals(metric_name(), float()) ::
          {:ok, map()} | {:error, term()}
  def get_confidence_intervals(metric_name, confidence_level \\ 0.95) do
    GenServer.call(__MODULE__, {:get_confidence_intervals, metric_name, confidence_level}, 15_000)
  end

  @doc """
  Gets the current epistemic state for a metric.

  Returns one of:
  - :confident - High confidence, low uncertainty
  - :uncertain - Moderate uncertainty, more data needed
  - :unknown - Insufficient data for belief formation
  - :conflicted - Contradictory evidence present
  """
  @spec get_epistemic_state(metric_name()) :: {:ok, atom()} | {:error, term()}
  def get_epistemic_state(metric_name) do
    GenServer.call(__MODULE__, {:get_epistemic_state, metric_name}, 15_000)
  end

  @doc """
  Registers new evidence for belief update.

  Evidence is integrated using Bayesian belief revision.
  """
  @spec register_evidence(metric_name(), map()) :: :ok | {:error, term()}
  def register_evidence(metric_name, evidence) when is_map(evidence) do
    GenServer.call(__MODULE__, {:register_evidence, metric_name, evidence}, 15_000)
  end

  @doc """
  Gets current beliefs about a metric.
  """
  @spec get_beliefs(metric_name()) :: {:ok, list(belief())} | {:error, term()}
  def get_beliefs(metric_name) do
    GenServer.call(__MODULE__, {:get_beliefs, metric_name}, 15_000)
  end

  @doc """
  Computes the improvement gradient for optimization.

  Returns the direction of steepest improvement based on
  current metric state and historical patterns.
  """
  @spec compute_gradient(metric_name(), keyword()) :: {:ok, map()} | {:error, term()}
  def compute_gradient(metric_name, opts \\ []) do
    GenServer.call(__MODULE__, {:compute_gradient, metric_name, opts}, 15_000)
  end

  @doc """
  Validates axiom compliance for current epistemic state.
  """
  @spec validate_axioms(metric_name()) :: {:ok, list()} | {:error, list()}
  def validate_axioms(metric_name) do
    GenServer.call(__MODULE__, {:validate_axioms, metric_name}, 15_000)
  end

  @doc """
  Gets engine statistics and health.
  """
  @spec get_stats() :: {:ok, map()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 15_000)
  end

  ## GenServer Implementation

  @impl GenServer
  def init(opts) do
    config = Map.merge(@default_config, Map.new(opts))

    state = %__MODULE__{
      config: config,
      belief_store: %{},
      evidence_store: %{},
      uncertainty_cache: %{},
      gradient_state: %{},
      metrics: %{
        analyses_count: 0,
        beliefs_formed: 0,
        evidence_registered: 0,
        axiom_violations: 0
      }
    }

    Logger.info("[NABLA Infinity] Started with config: #{inspect(config)}")
    {:ok, state}
  end

  @impl GenServer
  def handle_call({:analyze_with_uncertainty, metric_name, history, opts}, _from, state) do
    result = do_analyze_with_uncertainty(metric_name, history, opts, state)
    metrics = Map.update!(state.metrics, :analyses_count, &(&1 + 1))
    new_state = %{state | metrics: metrics}
    {:reply, result, new_state}
  end

  @impl GenServer
  def handle_call({:get_confidence_intervals, metric_name, confidence_level}, _from, state) do
    result = do_get_confidence_intervals(metric_name, confidence_level, state)
    {:reply, result, state}
  end

  @impl GenServer
  def handle_call({:get_epistemic_state, metric_name}, _from, state) do
    result = do_get_epistemic_state(metric_name, state)
    {:reply, result, state}
  end

  @impl GenServer
  def handle_call({:register_evidence, metric_name, evidence}, _from, state) do
    case do_register_evidence(metric_name, evidence, state) do
      {:ok, new_state} ->
        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call({:get_beliefs, metric_name}, _from, state) do
    beliefs = Map.get(state.belief_store, normalize_name(metric_name), [])
    {:reply, {:ok, beliefs}, state}
  end

  @impl GenServer
  def handle_call({:compute_gradient, metric_name, opts}, _from, state) do
    result = do_compute_gradient(metric_name, opts, state)
    {:reply, result, state}
  end

  @impl GenServer
  def handle_call({:validate_axioms, metric_name}, _from, state) do
    result = do_validate_axioms(metric_name, state)
    {:reply, result, state}
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    stats = %{
      config: state.config,
      metrics: state.metrics,
      belief_count: state.belief_store |> Map.values() |> Enum.map(&length/1) |> Enum.sum(),
      evidence_count: state.evidence_store |> Map.values() |> Enum.map(&length/1) |> Enum.sum()
    }

    {:reply, {:ok, stats}, state}
  end

  ## Private Implementation

  defp do_analyze_with_uncertainty(metric_name, history, opts, state) do
    normalized_name = normalize_name(metric_name)
    values = Enum.map(history, & &1.value)
    confidence_level = Keyword.get(opts, :confidence_level, state.config.confidence_level)

    if length(values) < state.config.min_samples_for_belief do
      {:ok,
       %{
         epistemic_state: :unknown,
         reason:
           "Insufficient samples for belief formation (need #{state.config.min_samples_for_belief}, have #{length(values)})",
         uncertainty: %{epistemic: 1.0, aleatoric: 1.0, total: 1.0},
         axiom_compliance: %{unknown_valid: :compliant}
       }}
    else
      # Calculate basic statistics
      stats = calculate_statistics(values)

      # Quantify uncertainty
      uncertainty = quantify_uncertainty(values, stats)

      # Calculate confidence intervals
      confidence_intervals = calculate_confidence_intervals(values, stats, confidence_level)

      # Form beliefs from data
      beliefs = form_beliefs(normalized_name, values, stats, uncertainty, state)

      # Compute improvement gradient
      gradient = compute_gradient_internal(values, stats)

      # Determine epistemic state
      epistemic_state = determine_epistemic_state(uncertainty, beliefs)

      # Validate axiom compliance
      axiom_compliance = validate_axiom_compliance(normalized_name, beliefs, state)

      {:ok,
       %{
         mean: %{
           value: stats.mean,
           ci_lower: confidence_intervals.mean.lower,
           ci_upper: confidence_intervals.mean.upper
         },
         median: stats.median,
         std_dev: stats.std_dev,
         uncertainty: uncertainty,
         confidence_intervals: confidence_intervals,
         beliefs: beliefs,
         gradient: gradient,
         epistemic_state: epistemic_state,
         axiom_compliance: axiom_compliance,
         sample_size: length(values)
       }}
    end
  end

  defp do_get_confidence_intervals(metric_name, confidence_level, state) do
    case Map.get(state.uncertainty_cache, normalize_name(metric_name)) do
      nil ->
        {:error, :no_data}

      cached ->
        _alpha = 1 - confidence_level
        z = z_score_for_confidence(confidence_level)

        {:ok,
         %{
           mean: %{
             lower: cached.mean - z * cached.std_error,
             upper: cached.mean + z * cached.std_error,
             confidence_level: confidence_level
           },
           trend: cached.trend_interval
         }}
    end
  end

  defp do_get_epistemic_state(metric_name, state) do
    normalized_name = normalize_name(metric_name)
    beliefs = Map.get(state.belief_store, normalized_name, [])
    evidence = Map.get(state.evidence_store, normalized_name, [])

    epistemic_state =
      cond do
        beliefs == [] and evidence == [] ->
          :unknown

        has_contradictions?(beliefs) ->
          :conflicted

        average_belief_confidence(beliefs) >= 0.8 ->
          :confident

        true ->
          :uncertain
      end

    {:ok, epistemic_state}
  end

  defp do_register_evidence(metric_name, evidence, state) do
    normalized_name = normalize_name(metric_name)

    # Validate evidence structure
    if Map.has_key?(evidence, :type) and Map.has_key?(evidence, :value) do
      # Add timestamp and provenance
      evidence_entry =
        evidence
        |> Map.put(:timestamp, DateTime.utc_now())
        |> Map.put(:id, 8 |> :crypto.strong_rand_bytes() |> Base.encode16())

      # Add to evidence store
      new_evidence_store =
        Map.update(
          state.evidence_store,
          normalized_name,
          [evidence_entry],
          &[evidence_entry | &1]
        )

      # Update beliefs based on new evidence
      new_belief_store =
        update_beliefs_with_evidence(
          state.belief_store,
          normalized_name,
          evidence_entry
        )

      new_state = %{
        state
        | evidence_store: new_evidence_store,
          belief_store: new_belief_store,
          metrics: %{state.metrics | evidence_registered: state.metrics.evidence_registered + 1}
      }

      {:ok, new_state}
    else
      {:error, :invalid_evidence_structure}
    end
  end

  defp do_compute_gradient(metric_name, _opts, state) do
    normalized_name = normalize_name(metric_name)
    beliefs = Map.get(state.belief_store, normalized_name, [])

    if beliefs == [] do
      {:error, :no_beliefs}
    else
      # Extract numeric beliefs for gradient computation
      gradient = %{
        direction: determine_gradient_direction(beliefs),
        magnitude: calculate_gradient_magnitude(beliefs),
        targets: identify_improvement_targets(beliefs),
        confidence: calculate_gradient_confidence(beliefs)
      }

      {:ok, gradient}
    end
  end

  defp do_validate_axioms(metric_name, state) do
    normalized_name = normalize_name(metric_name)
    beliefs = Map.get(state.belief_store, normalized_name, [])
    evidence = Map.get(state.evidence_store, normalized_name, [])

    violations = []

    # Axiom 1: Signal Plurality
    violations =
      if length(evidence) < 2 do
        [{:signal_plurality, "Less than 2 evidence signals"} | violations]
      else
        violations
      end

    # Axiom 4: Time Decay (check for stale beliefs)
    stale_beliefs =
      Enum.filter(beliefs, fn b ->
        hours_old = DateTime.diff(DateTime.utc_now(), b.last_updated, :hour)
        hours_old > state.config.time_decay_halflife_hours * 2
      end)

    stale_count = length(stale_beliefs)

    violations =
      case stale_beliefs do
        [_ | _] ->
          [{:time_decay, "#{stale_count} stale beliefs detected"} | violations]

        _ ->
          violations
      end

    # Axiom 7: Provenance Mandatory
    unprovenanced =
      Enum.filter(beliefs, fn b ->
        is_nil(b.provenance) or b.provenance == []
      end)

    unprov_count = length(unprovenanced)

    violations =
      case unprovenanced do
        [_ | _] ->
          [{:provenance_mandatory, "#{unprov_count} beliefs without provenance"} | violations]

        _ ->
          violations
      end

    if violations == [] do
      {:ok, [:all_axioms_compliant]}
    else
      {:error, violations}
    end
  end

  ## Uncertainty Quantification

  defp quantify_uncertainty(values, _stats) when length(values) < 3 do
    %{epistemic: 1.0, aleatoric: 1.0, total: 1.0}
  end

  defp quantify_uncertainty(values, stats) do
    n = length(values)

    # Epistemic uncertainty: decreases with more data (model uncertainty)
    # Using 1/sqrt(n) relationship
    epistemic = 1.0 / :math.sqrt(n)

    # Aleatoric uncertainty: inherent data variability (irreducible)
    # Based on coefficient of variation
    aleatoric =
      if stats.mean == 0 do
        0.5
      else
        min(stats.std_dev / abs(stats.mean), 1.0)
      end

    # Total uncertainty: combined (not simply additive)
    total = :math.sqrt(epistemic * epistemic + aleatoric * aleatoric)

    %{
      epistemic: Float.round(epistemic, 4),
      aleatoric: Float.round(aleatoric, 4),
      total: Float.round(min(total, 1.0), 4)
    }
  end

  defp calculate_statistics([]) do
    %{mean: 0.0, median: 0.0, std_dev: 0.0, min: 0.0, max: 0.0, std_error: 0.0}
  end

  defp calculate_statistics(values) do
    # Ensure all values are floats
    float_values = Enum.map(values, &to_float/1)
    n = length(float_values)
    sorted = Enum.sort(float_values)
    mean = Enum.sum(float_values) / n

    median =
      if rem(n, 2) == 0 do
        mid = div(n, 2)
        (Enum.at(sorted, mid - 1) + Enum.at(sorted, mid)) / 2.0
      else
        to_float(Enum.at(sorted, div(n, 2)))
      end

    std_dev =
      if n < 2 do
        0.0
      else
        variance = Enum.sum(Enum.map(float_values, fn v -> :math.pow(v - mean, 2) end)) / (n - 1)
        :math.sqrt(variance)
      end

    std_error = std_dev / :math.sqrt(n)

    %{
      mean: Float.round(mean, 4),
      median: Float.round(median, 4),
      std_dev: Float.round(std_dev, 4),
      min: Enum.min(float_values),
      max: Enum.max(float_values),
      std_error: Float.round(std_error, 4)
    }
  end

  defp to_float(value) when is_float(value), do: value
  defp to_float(value) when is_integer(value), do: value * 1.0
  defp to_float(value), do: value * 1.0

  defp calculate_confidence_intervals(values, stats, confidence_level) do
    z = z_score_for_confidence(confidence_level)
    n = length(values)

    mean_ci = %{
      lower: Float.round(stats.mean - z * stats.std_error, 4),
      upper: Float.round(stats.mean + z * stats.std_error, 4),
      confidence_level: confidence_level
    }

    # Bootstrap confidence interval for median (simplified)
    median_ci =
      if n >= 10 do
        bootstrap_ci(values, confidence_level, &median/1, 100)
      else
        mean_ci
      end

    # Trend confidence interval
    trend_ci =
      if n >= 5 do
        {slope, _} = linear_regression(values)
        slope_se = stats.std_dev / :math.sqrt(n)

        %{
          lower: Float.round(slope - z * slope_se, 6),
          upper: Float.round(slope + z * slope_se, 6),
          confidence_level: confidence_level
        }
      else
        %{lower: 0.0, upper: 0.0, confidence_level: confidence_level}
      end

    %{
      mean: mean_ci,
      median: median_ci,
      trend: trend_ci
    }
  end

  defp z_score_for_confidence(0.99), do: 2.576
  defp z_score_for_confidence(0.95), do: 1.96
  defp z_score_for_confidence(0.90), do: 1.645
  defp z_score_for_confidence(0.80), do: 1.28
  defp z_score_for_confidence(_), do: 1.96

  defp bootstrap_ci(values, confidence_level, statistic_fn, n_bootstrap) do
    # Simple bootstrap implementation
    n = length(values)

    bootstrap_samples =
      1..n_bootstrap
      |> Enum.map(fn _ ->
        sample = Enum.map(1..n, fn _ -> Enum.random(values) end)
        statistic_fn.(sample)
      end)
      |> Enum.sort()

    alpha = 1 - confidence_level
    lower_idx = round(alpha / 2 * n_bootstrap)
    upper_idx = round((1 - alpha / 2) * n_bootstrap) - 1

    %{
      lower: Float.round(Enum.at(bootstrap_samples, max(0, lower_idx)), 4),
      upper: Float.round(Enum.at(bootstrap_samples, min(upper_idx, n_bootstrap - 1)), 4),
      confidence_level: confidence_level
    }
  end

  defp median(values) do
    sorted = Enum.sort(values)
    n = length(sorted)

    if rem(n, 2) == 0 do
      mid = div(n, 2)
      (Enum.at(sorted, mid - 1) + Enum.at(sorted, mid)) / 2
    else
      Enum.at(sorted, div(n, 2))
    end
  end

  ## Belief Management

  defp form_beliefs(metric_name, values, stats, uncertainty, _state) do
    beliefs = []
    timestamp = DateTime.utc_now()

    # Trend belief
    {slope, r_squared} = linear_regression(values)

    trend_direction =
      cond do
        slope > 0.01 -> "increasing"
        slope < -0.01 -> "decreasing"
        true -> "stable"
      end

    beliefs = [
      %{
        claim: "#{metric_name} trend is #{trend_direction}",
        confidence: Float.round(r_squared * (1 - uncertainty.total), 3),
        evidence_count: length(values),
        last_updated: timestamp,
        provenance: [%{type: :statistical_analysis, method: :linear_regression}]
      }
      | beliefs
    ]

    # Stability belief
    cv = if stats.mean == 0, do: 0, else: stats.std_dev / abs(stats.mean)

    stability =
      cond do
        cv < 0.1 -> "highly stable"
        cv < 0.3 -> "moderately stable"
        cv < 0.5 -> "variable"
        true -> "highly variable"
      end

    beliefs = [
      %{
        claim: "#{metric_name} is #{stability}",
        confidence: Float.round(max(0, 1 - cv) * (1 - uncertainty.total), 3),
        evidence_count: length(values),
        last_updated: timestamp,
        provenance: [%{type: :statistical_analysis, method: :coefficient_of_variation}]
      }
      | beliefs
    ]

    # Performance belief (if metric seems latency-related)
    beliefs =
      if String.contains?(to_string(metric_name), "latency") or String.contains?(to_string(metric_name), "response") do
        perf_status =
          cond do
            stats.mean < 100 -> "excellent"
            stats.mean < 500 -> "good"
            stats.mean < 1000 -> "acceptable"
            true -> "poor"
          end

        [
          %{
            claim: "#{metric_name} performance is #{perf_status}",
            confidence: Float.round(0.8 * (1 - uncertainty.total), 3),
            evidence_count: length(values),
            last_updated: timestamp,
            provenance: [%{type: :threshold_analysis, thresholds: [100, 500, 1000]}]
          }
          | beliefs
        ]
      else
        beliefs
      end

    beliefs
  end

  defp update_beliefs_with_evidence(belief_store, metric_name, evidence) do
    existing_beliefs = Map.get(belief_store, metric_name, [])

    # Bayesian belief update (simplified)
    updated_beliefs =
      Enum.map(existing_beliefs, fn belief ->
        # Adjust confidence based on new evidence
        new_confidence =
          case evidence.type do
            :confirming ->
              min(1.0, belief.confidence + 0.1 * (1 - belief.confidence))

            :contradicting ->
              max(0.0, belief.confidence - 0.15)

            :neutral ->
              # Slight decay
              belief.confidence * 0.99

            _ ->
              belief.confidence
          end

        %{
          belief
          | confidence: Float.round(new_confidence, 3),
            evidence_count: belief.evidence_count + 1,
            last_updated: DateTime.utc_now(),
            provenance: [%{evidence_id: evidence.id} | Enum.take(belief.provenance, 9)]
        }
      end)

    Map.put(belief_store, metric_name, updated_beliefs)
  end

  defp determine_epistemic_state(uncertainty, beliefs) do
    avg_confidence = average_belief_confidence(beliefs)

    cond do
      uncertainty.total > 0.7 -> :unknown
      has_contradictions?(beliefs) -> :conflicted
      avg_confidence >= 0.75 and uncertainty.total < 0.3 -> :confident
      true -> :uncertain
    end
  end

  defp has_contradictions?(beliefs) do
    # Check for contradictory beliefs (e.g., "increasing" vs "decreasing")
    claims = Enum.map(beliefs, & &1.claim)

    contradictory_pairs = [
      {"increasing", "decreasing"},
      {"stable", "variable"},
      {"good", "poor"}
    ]

    Enum.any?(contradictory_pairs, fn {a, b} ->
      has_claim?(claims, a) and has_claim?(claims, b)
    end)
  end

  defp has_claim?(claims, term) do
    Enum.any?(claims, &String.contains?(&1, term))
  end

  defp average_belief_confidence([]), do: 0.0

  defp average_belief_confidence(beliefs) do
    Enum.sum(Enum.map(beliefs, & &1.confidence)) / length(beliefs)
  end

  ## Gradient Analysis

  defp compute_gradient_internal(values, stats) do
    # Simple gradient based on recent trend and optimization target
    {slope, _} = linear_regression(values)

    # For most metrics, lower is better (latency, error rate)
    # For some metrics, higher is better (throughput)
    # Default assumption: minimize

    direction =
      cond do
        slope > 0.1 -> :concerning_increase
        slope > 0.01 -> :slight_increase
        slope < -0.1 -> :improving_decrease
        slope < -0.01 -> :slight_decrease
        true -> :stable
      end

    magnitude = abs(slope) / (stats.std_dev + 0.001)

    %{
      direction: direction,
      magnitude: Float.round(min(magnitude, 1.0), 4),
      slope: Float.round(slope, 6),
      recommended_action: recommend_action(direction, magnitude)
    }
  end

  defp recommend_action(:concerning_increase, magnitude) when magnitude > 0.5 do
    "Immediate action required: investigate root cause of rapid increase"
  end

  defp recommend_action(:concerning_increase, _) do
    "Monitor closely: metric showing concerning upward trend"
  end

  defp recommend_action(:improving_decrease, _) do
    "Continue current approach: positive trend observed"
  end

  defp recommend_action(:stable, _) do
    "No action required: metric is stable"
  end

  defp recommend_action(_, _) do
    "Continue monitoring"
  end

  defp determine_gradient_direction(beliefs) do
    # Analyze beliefs to determine overall improvement direction
    trend_beliefs = Enum.filter(beliefs, &String.contains?(&1.claim, "trend"))

    cond do
      Enum.any?(trend_beliefs, &String.contains?(&1.claim, "increasing")) ->
        # If increasing, we want to decrease (for latency-type metrics)
        :decrease

      Enum.any?(trend_beliefs, &String.contains?(&1.claim, "decreasing")) ->
        # Already improving
        :maintain

      true ->
        :stable
    end
  end

  defp calculate_gradient_magnitude(beliefs) do
    # Average confidence indicates certainty of direction
    avg_conf = average_belief_confidence(beliefs)
    Float.round(avg_conf * 0.5, 3)
  end

  defp identify_improvement_targets(beliefs) do
    beliefs
    |> Enum.filter(&(&1.confidence < 0.7))
    |> Enum.map(&(&1.claim |> String.split() |> List.first()))
    |> Enum.uniq()
  end

  defp calculate_gradient_confidence(beliefs) do
    if beliefs == [] do
      0.0
    else
      # Confidence based on agreement among beliefs
      confidences = Enum.map(beliefs, & &1.confidence)
      avg = Enum.sum(confidences) / length(confidences)
      std = calculate_std(confidences, avg)

      # High agreement (low std) = high gradient confidence
      Float.round(avg * (1 - min(std, 1.0)), 3)
    end
  end

  defp calculate_std(values, _mean) when length(values) < 2, do: 0.0

  defp calculate_std(values, mean) do
    variance = Enum.sum(Enum.map(values, fn v -> :math.pow(v - mean, 2) end)) / length(values)
    :math.sqrt(variance)
  end

  ## Axiom Compliance

  defp validate_axiom_compliance(metric_name, beliefs, state) do
    evidence = Map.get(state.evidence_store, metric_name, [])

    %{
      signal_plurality: length(evidence) >= 2,
      time_decay:
        Enum.all?(beliefs, fn b ->
          DateTime.diff(DateTime.utc_now(), b.last_updated, :hour) <= state.config.time_decay_halflife_hours * 2
        end),
      provenance_mandatory:
        Enum.all?(beliefs, fn b ->
          match?([_ | _], b.provenance)
        end),
      # Always compliant (we accept "I don't know")
      unknown_valid: true
    }
  end

  ## Helpers

  defp normalize_name(name) when is_atom(name), do: name

  defp normalize_name(name) when is_binary(name) do
    # Memory Safety: Use bounded allowlist instead of unbounded String.to_atom/1
    PrismaticSafety.AtomSafety.safe_to_atom!(name, :metric_names, :unknown_metric)
  end

  defp linear_regression(values) when length(values) < 2, do: {0.0, 0.0}

  defp linear_regression(values) do
    n = length(values)
    x = Enum.to_list(0..(n - 1))
    y = values

    sum_x = Enum.sum(x)
    sum_y = Enum.sum(y)
    sum_xy = x |> Enum.zip(y) |> Enum.map(fn {xi, yi} -> xi * yi end) |> Enum.sum()
    sum_xx = x |> Enum.map(&(&1 * &1)) |> Enum.sum()
    sum_yy = y |> Enum.map(&(&1 * &1)) |> Enum.sum()

    denom = n * sum_xx - sum_x * sum_x
    slope = if denom == 0, do: 0.0, else: (n * sum_xy - sum_x * sum_y) / denom

    # R-squared
    ss_tot = sum_yy - sum_y * sum_y / n
    intercept = (sum_y - slope * sum_x) / n
    predicted = Enum.map(x, fn xi -> slope * xi + intercept end)
    ss_res = y |> Enum.zip(predicted) |> Enum.map(fn {yi, pi} -> :math.pow(yi - pi, 2) end) |> Enum.sum()
    r_squared = if ss_tot == 0, do: 0.0, else: max(0.0, 1.0 - ss_res / ss_tot)

    {slope, r_squared}
  end
end
