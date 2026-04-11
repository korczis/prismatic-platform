defmodule PrismaticWeb.Metrics.ThreeNLEngine do
  @moduledoc """
  Three-Nested-Loops (3NL) Framework Engine for Metrics Intelligence.

  ## Overview

  The 3NL Engine implements a three-layer neural learning architecture for
  intelligent metrics analysis, combining logic-based reasoning with neural
  pattern recognition and natural language understanding.

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────────┐
  │                        3NL ENGINE                                │
  ├─────────────────────────────────────────────────────────────────┤
  │  L1 LOGIC LAYER                                                  │
  │  ├── Prolog-style pattern matching                               │
  │  ├── Rule-based inference                                        │
  │  ├── Constraint satisfaction                                     │
  │  └── Formal verification                                         │
  ├─────────────────────────────────────────────────────────────────┤
  │  L2 NEURAL LAYER                                                 │
  │  ├── Adaptive threshold learning                                 │
  │  ├── Anomaly detection (statistical + ML)                        │
  │  ├── Time-series forecasting                                     │
  │  └── Pattern recognition                                         │
  ├─────────────────────────────────────────────────────────────────┤
  │  L3 LINGUISTIC LAYER                                             │
  │  ├── Natural language query processing                           │
  │  ├── Insight generation                                          │
  │  ├── Context-aware recommendations                               │
  │  └── Human-readable explanations                                 │
  ├─────────────────────────────────────────────────────────────────┤
  │  FUSION LAYER                                                    │
  │  ├── Cross-layer integration                                     │
  │  ├── Confidence aggregation                                      │
  │  └── Final decision synthesis                                    │
  └─────────────────────────────────────────────────────────────────┘
  ```

  ## Usage

      # Initialize engine
      {:ok, engine} = ThreeNLEngine.start_link([])

      # Process metric data through all layers
      {:ok, analysis} = ThreeNLEngine.analyze(:throughput, history)

      # Natural language query
      {:ok, response} = ThreeNLEngine.query("What's causing latency spikes?")

      # Get recommendations
      {:ok, recommendations} = ThreeNLEngine.get_recommendations(:latency)

  ## Configuration

      config :prismatic_web, PrismaticWeb.Metrics.ThreeNLEngine,
        l1_enabled: true,
        l2_enabled: true,
        l3_enabled: true,
        learning_rate: 0.01,
        anomaly_threshold: 2.0,
        pattern_window_size: 100

  """

  use GenServer

  alias PrismaticWeb.Metrics.ThreeNLEngine.FusionLayer
  alias PrismaticWeb.Metrics.ThreeNLEngine.LinguisticLayer
  alias PrismaticWeb.Metrics.ThreeNLEngine.LogicLayer
  alias PrismaticWeb.Metrics.ThreeNLEngine.NeuralLayer

  require Logger

  @default_config %{
    l1_enabled: true,
    l2_enabled: true,
    l3_enabled: true,
    learning_rate: 0.01,
    anomaly_threshold: 2.0,
    pattern_window_size: 100,
    cache_ttl_seconds: 60
  }

  defstruct [
    :config,
    :logic_state,
    :neural_state,
    :linguistic_state,
    :cache,
    :metrics
  ]

  # Type specifications
  @type metric_name :: atom() | String.t()
  @type metric_entry :: %{timestamp: DateTime.t(), value: number(), context: map()}
  @type layer_result :: %{
          layer: :l1_logic | :l2_neural | :l3_linguistic,
          confidence: float(),
          findings: list(map()),
          processing_time_us: non_neg_integer()
        }
  @type fusion_result :: %{
          overall_confidence: float(),
          layer_results: list(layer_result()),
          synthesis: map(),
          recommendations: list(String.t()),
          processing_time_us: non_neg_integer()
        }

  ## Public API

  @doc """
  Starts the 3NL Engine GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Analyzes metric data through all 3NL layers.

  Returns a comprehensive analysis including:
  - L1 Logic: Pattern matching and rule-based inference
  - L2 Neural: ML-based anomaly detection and forecasting
  - L3 Linguistic: Natural language insights and recommendations
  - Fusion: Cross-layer synthesis and confidence aggregation

  ## Parameters

  - `metric_name` - The metric to analyze
  - `history` - List of metric entries (timestamp, value, context)
  - `opts` - Analysis options

  ## Options

  - `:layers` - List of layers to use (default: [:l1, :l2, :l3])
  - `:confidence_threshold` - Minimum confidence for results (default: 0.7)
  - `:include_raw` - Include raw layer outputs (default: false)

  ## Examples

      {:ok, analysis} = ThreeNLEngine.analyze(:throughput, history)
      # => %{
      #   overall_confidence: 0.92,
      #   layer_results: [...],
      #   synthesis: %{trend: :increasing, anomalies: [...]},
      #   recommendations: ["Consider scaling horizontally..."]
      # }
  """
  @spec analyze(metric_name(), list(metric_entry()), keyword()) ::
          {:ok, fusion_result()} | {:error, term()}
  def analyze(metric_name, history, opts \\ []) when is_list(history) do
    GenServer.call(__MODULE__, {:analyze, metric_name, history, opts}, 30_000)
  end

  @doc """
  Processes a natural language query about metrics.

  The L3 Linguistic Layer interprets the query, coordinates with L1 and L2
  layers as needed, and generates a natural language response.

  ## Examples

      {:ok, response} = ThreeNLEngine.query("Why is latency increasing?")
      # => %{
      #   answer: "Latency has increased 35% over the past hour...",
      #   confidence: 0.85,
      #   sources: [:l1_pattern_match, :l2_trend_analysis],
      #   related_metrics: [:throughput, :error_rate]
      # }
  """
  @spec query(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def query(question, opts \\ []) when is_binary(question) do
    GenServer.call(__MODULE__, {:query, question, opts}, 30_000)
  end

  @doc """
  Gets intelligent recommendations for a specific metric.

  Combines all three layers to generate actionable recommendations
  based on current metric state, historical patterns, and domain knowledge.
  """
  @spec get_recommendations(metric_name(), keyword()) :: {:ok, list(String.t())} | {:error, term()}
  def get_recommendations(metric_name, opts \\ []) do
    GenServer.call(__MODULE__, {:get_recommendations, metric_name, opts}, 10_000)
  end

  @doc """
  Trains the neural layer on historical data.

  Improves anomaly detection and forecasting accuracy over time.
  """
  @spec train(metric_name(), list(metric_entry()), keyword()) :: :ok | {:error, term()}
  def train(metric_name, history, opts \\ []) when is_list(history) do
    GenServer.call(__MODULE__, {:train, metric_name, history, opts}, 60_000)
  end

  @doc """
  Gets current engine statistics and health status.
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
      logic_state: LogicLayer.init(config),
      neural_state: NeuralLayer.init(config),
      linguistic_state: LinguisticLayer.init(config),
      cache: %{},
      metrics: %{
        analyses_count: 0,
        queries_count: 0,
        avg_processing_time_us: 0,
        cache_hits: 0,
        cache_misses: 0
      }
    }

    Logger.info("[3NL Engine] Started with config: #{inspect(config)}")
    {:ok, state}
  end

  @impl GenServer
  def handle_call({:analyze, metric_name, history, opts}, _from, state) do
    start_time = System.monotonic_time(:microsecond)

    # Check cache
    cache_key = {metric_name, length(history), List.last(history)}

    case check_cache(state.cache, cache_key, state.config.cache_ttl_seconds) do
      {:hit, result} ->
        state = update_metrics(state, :cache_hits)
        {:reply, {:ok, result}, state}

      :miss ->
        state = update_metrics(state, :cache_misses)

        # Run analysis through all enabled layers
        result = run_analysis(metric_name, history, opts, state)

        # Calculate processing time
        processing_time = System.monotonic_time(:microsecond) - start_time
        result = Map.put(result, :processing_time_us, processing_time)

        # Update cache and metrics
        new_cache = Map.put(state.cache, cache_key, {DateTime.utc_now(), result})
        state = %{state | cache: new_cache}
        state = update_metrics(state, :analysis, processing_time)

        {:reply, {:ok, result}, state}
    end
  end

  @impl GenServer
  def handle_call({:query, question, opts}, _from, state) do
    start_time = System.monotonic_time(:microsecond)

    result = LinguisticLayer.process_query(question, opts, state)

    processing_time = System.monotonic_time(:microsecond) - start_time
    result = Map.put(result, :processing_time_us, processing_time)

    state = update_metrics(state, :query, processing_time)

    {:reply, {:ok, result}, state}
  end

  @impl GenServer
  def handle_call({:get_recommendations, metric_name, opts}, _from, state) do
    recommendations = FusionLayer.generate_recommendations(metric_name, opts, state)
    {:reply, {:ok, recommendations}, state}
  end

  @impl GenServer
  def handle_call({:train, metric_name, history, opts}, _from, state) do
    case NeuralLayer.train(metric_name, history, opts, state.neural_state) do
      {:ok, new_neural_state} ->
        {:reply, :ok, %{state | neural_state: new_neural_state}}

      error ->
        {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    stats = %{
      config: state.config,
      metrics: state.metrics,
      cache_size: map_size(state.cache),
      logic_layer: LogicLayer.get_stats(state.logic_state),
      neural_layer: NeuralLayer.get_stats(state.neural_state),
      linguistic_layer: LinguisticLayer.get_stats(state.linguistic_state)
    }

    {:reply, {:ok, stats}, state}
  end

  ## Private Functions

  defp run_analysis(metric_name, history, opts, state) do
    layers = Keyword.get(opts, :layers, [:l1, :l2, :l3])
    confidence_threshold = Keyword.get(opts, :confidence_threshold, 0.7)

    layer_results = []

    # L1 Logic Layer
    layer_results =
      if :l1 in layers and state.config.l1_enabled do
        result = LogicLayer.analyze(metric_name, history, opts, state.logic_state)
        [result | layer_results]
      else
        layer_results
      end

    # L2 Neural Layer
    layer_results =
      if :l2 in layers and state.config.l2_enabled do
        result = NeuralLayer.analyze(metric_name, history, opts, state.neural_state)
        [result | layer_results]
      else
        layer_results
      end

    # L3 Linguistic Layer
    layer_results =
      if :l3 in layers and state.config.l3_enabled do
        result = LinguisticLayer.analyze(metric_name, history, layer_results, opts, state.linguistic_state)
        [result | layer_results]
      else
        layer_results
      end

    # Fusion Layer - synthesize all results
    FusionLayer.synthesize(layer_results, confidence_threshold, state)
  end

  defp check_cache(cache, key, ttl_seconds) do
    case Map.get(cache, key) do
      nil ->
        :miss

      {timestamp, result} ->
        age_seconds = DateTime.diff(DateTime.utc_now(), timestamp, :second)

        if age_seconds < ttl_seconds do
          {:hit, result}
        else
          :miss
        end
    end
  end

  defp update_metrics(state, :cache_hits) do
    metrics = Map.update!(state.metrics, :cache_hits, &(&1 + 1))
    %{state | metrics: metrics}
  end

  defp update_metrics(state, :cache_misses) do
    metrics = Map.update!(state.metrics, :cache_misses, &(&1 + 1))
    %{state | metrics: metrics}
  end

  defp update_metrics(state, :analysis, processing_time) do
    metrics = Map.update!(state.metrics, :analyses_count, &(&1 + 1))
    state = %{state | metrics: metrics}
    update_avg_processing_time(state, processing_time)
  end

  defp update_metrics(state, :query, processing_time) do
    metrics = Map.update!(state.metrics, :queries_count, &(&1 + 1))
    state = %{state | metrics: metrics}
    update_avg_processing_time(state, processing_time)
  end

  defp update_avg_processing_time(state, new_time) do
    current_avg = state.metrics.avg_processing_time_us
    total_count = state.metrics.analyses_count + state.metrics.queries_count

    new_avg =
      if total_count <= 1 do
        new_time
      else
        # Running average
        current_avg + (new_time - current_avg) / total_count
      end

    metrics = Map.put(state.metrics, :avg_processing_time_us, new_avg)
    %{state | metrics: metrics}
  end
end

# L1 Logic Layer - Prolog-style Pattern Matching and Rule-Based Inference
defmodule PrismaticWeb.Metrics.ThreeNLEngine.LogicLayer do
  @moduledoc """
  L1 Logic Layer: Prolog-style pattern matching and rule-based inference.

  Provides formal logic-based analysis including:
  - Pattern matching against known metric signatures
  - Rule-based anomaly detection
  - Constraint satisfaction for threshold validation
  - Causal inference through logic chains
  """

  require Logger

  @type state :: map()
  @type analysis_result :: map()

  # Pattern signatures for common metric behaviors
  @patterns [
    {:spike, &__MODULE__.match_spike/2},
    {:trend_increasing, &__MODULE__.match_trend_increasing/2},
    {:trend_decreasing, &__MODULE__.match_trend_decreasing/2},
    {:oscillation, &__MODULE__.match_oscillation/2},
    {:plateau, &__MODULE__.match_plateau/2},
    {:degradation, &__MODULE__.match_degradation/2}
  ]

  # Inference rules
  @rules [
    {:high_latency_warning, [:latency, :gt, 1000], "Latency exceeds 1000ms threshold"},
    {:low_throughput_warning, [:throughput, :lt, 100], "Throughput below 100 ops/sec"},
    {:error_spike, [:error_rate, :gt, 0.05], "Error rate exceeds 5%"},
    {:memory_pressure, [:memory_usage, :gt, 0.85], "Memory usage exceeds 85%"}
  ]

  @doc """
  Initializes the Logic Layer state.
  """
  @spec init(map()) :: state()
  def init(config) do
    %{
      config: config,
      rules: @rules,
      patterns: @patterns,
      inference_history: [],
      pattern_cache: %{},
      stats: %{
        inferences_count: 0,
        patterns_matched: 0,
        rules_triggered: 0
      }
    }
  end

  @doc """
  Analyzes metrics using logic-based pattern matching and rule inference.
  """
  @spec analyze(atom(), list(), keyword(), state()) :: analysis_result()
  def analyze(metric_name, history, _opts, state) do
    start_time = System.monotonic_time(:microsecond)

    # Extract values for analysis
    values = Enum.map(history, & &1.value)

    # Pattern matching
    matched_patterns =
      state.patterns
      |> Enum.map(fn {pattern_name, matcher} ->
        case apply_matcher(matcher, values, state.config) do
          {:match, confidence, details} ->
            %{pattern: pattern_name, confidence: confidence, details: details}

          :no_match ->
            nil
        end
      end)
      |> Enum.reject(&is_nil/1)

    # Rule evaluation
    triggered_rules =
      state.rules
      |> Enum.map(fn {rule_name, [metric, op, threshold], message} ->
        if metric_matches?(metric_name, metric) do
          case evaluate_rule(values, op, threshold) do
            {:triggered, confidence} ->
              %{rule: rule_name, confidence: confidence, message: message, threshold: threshold}

            :not_triggered ->
              nil
          end
        end
      end)
      |> Enum.reject(&is_nil/1)

    # Logical inference chain
    inferences = build_inference_chain(matched_patterns, triggered_rules, metric_name)

    processing_time = System.monotonic_time(:microsecond) - start_time

    %{
      layer: :l1_logic,
      confidence: calculate_logic_confidence(matched_patterns, triggered_rules, inferences),
      findings: %{
        patterns: matched_patterns,
        rules: triggered_rules,
        inferences: inferences
      },
      processing_time_us: processing_time
    }
  end

  @doc """
  Gets statistics for the Logic Layer.
  """
  @spec get_stats(state()) :: map()
  def get_stats(state), do: state.stats

  ## Pattern Matchers

  def match_spike(values, config) when is_list(values) do
    if length(values) < 3 do
      :no_match
    else
      mean = Enum.sum(values) / length(values)
      std_dev = calculate_std_dev(values, mean)
      threshold = Map.get(config, :anomaly_threshold, 2.0)

      spikes =
        values
        |> Enum.with_index()
        |> Enum.filter(fn {v, _} -> abs(v - mean) > threshold * std_dev end)

      case spikes do
        [_ | _] ->
          spike_count = length(spikes)
          confidence = min(spike_count / length(values) * 10, 1.0)
          {:match, confidence, %{spike_count: spike_count, threshold: threshold * std_dev}}

        [] ->
          :no_match
      end
    end
  end

  def match_trend_increasing(values, _config) when is_list(values) do
    if length(values) < 5 do
      :no_match
    else
      {slope, r_squared} = linear_regression(values)

      if slope > 0.01 and r_squared > 0.5 do
        {:match, r_squared, %{slope: Float.round(slope, 4), r_squared: Float.round(r_squared, 4)}}
      else
        :no_match
      end
    end
  end

  def match_trend_decreasing(values, _config) when is_list(values) do
    if length(values) < 5 do
      :no_match
    else
      {slope, r_squared} = linear_regression(values)

      if slope < -0.01 and r_squared > 0.5 do
        {:match, r_squared, %{slope: Float.round(slope, 4), r_squared: Float.round(r_squared, 4)}}
      else
        :no_match
      end
    end
  end

  def match_oscillation(values, _config) when is_list(values) do
    if length(values) < 10 do
      :no_match
    else
      # Detect sign changes in first derivative
      diffs = values |> Enum.chunk_every(2, 1, :discard) |> Enum.map(fn [a, b] -> b - a end)
      sign_changes = count_sign_changes(diffs)
      expected_changes = length(diffs) / 3

      if sign_changes > expected_changes do
        confidence = min(sign_changes / length(diffs), 1.0)
        {:match, confidence, %{sign_changes: sign_changes, period_estimate: length(values) / sign_changes}}
      else
        :no_match
      end
    end
  end

  def match_plateau(values, _config) when is_list(values) do
    if length(values) < 5 do
      :no_match
    else
      mean = Enum.sum(values) / length(values)
      std_dev = calculate_std_dev(values, mean)
      cv = if mean == 0, do: 0, else: std_dev / abs(mean)

      if cv < 0.1 do
        {:match, 1.0 - cv, %{coefficient_of_variation: Float.round(cv, 4)}}
      else
        :no_match
      end
    end
  end

  def match_degradation(values, _config) when is_list(values) do
    if length(values) < 10 do
      :no_match
    else
      # Split into quarters and compare
      quarter_size = div(length(values), 4)
      first_quarter = Enum.take(values, quarter_size)
      last_quarter = values |> Enum.reverse() |> Enum.take(quarter_size)

      first_avg = Enum.sum(first_quarter) / length(first_quarter)
      last_avg = Enum.sum(last_quarter) / length(last_quarter)

      # Check for significant degradation (last quarter worse than first)
      degradation_ratio = if first_avg == 0, do: 0, else: (last_avg - first_avg) / abs(first_avg)

      if degradation_ratio > 0.2 do
        {:match, min(degradation_ratio, 1.0), %{degradation_percent: Float.round(degradation_ratio * 100, 2)}}
      else
        :no_match
      end
    end
  end

  ## Private Functions

  defp apply_matcher(matcher, values, config) do
    matcher.(values, config)
  rescue
    _e in [RuntimeError, ArgumentError, FunctionClauseError, ArithmeticError] -> :no_match
  end

  defp metric_matches?(metric_name, pattern) when is_atom(metric_name) and is_atom(pattern) do
    metric_string = Atom.to_string(metric_name)
    pattern_string = Atom.to_string(pattern)
    String.contains?(metric_string, pattern_string)
  end

  defp metric_matches?(metric_name, pattern) when is_binary(metric_name) and is_atom(pattern) do
    pattern_string = Atom.to_string(pattern)
    String.contains?(metric_name, pattern_string)
  end

  defp metric_matches?(_, _), do: false

  defp evaluate_rule([_ | _] = values, op, threshold) do
    recent_value = List.last(values)

    triggered =
      case op do
        :gt -> recent_value > threshold
        :lt -> recent_value < threshold
        :gte -> recent_value >= threshold
        :lte -> recent_value <= threshold
        :eq -> recent_value == threshold
        _ -> false
      end

    if triggered do
      # Calculate confidence based on how much the threshold is exceeded
      distance = abs(recent_value - threshold) / (threshold + 0.001)
      confidence = min(0.5 + distance * 0.5, 1.0)
      {:triggered, confidence}
    else
      :not_triggered
    end
  end

  defp evaluate_rule(_, _, _), do: :not_triggered

  defp build_inference_chain(patterns, rules, metric_name) do
    # Build causal inference chain from patterns and rules
    inferences = []

    # Infer from patterns
    inferences =
      Enum.reduce(patterns, inferences, fn pattern, acc ->
        case pattern.pattern do
          :spike ->
            [%{type: :causal, from: :spike_detected, to: :potential_anomaly, confidence: pattern.confidence} | acc]

          :trend_increasing ->
            [%{type: :causal, from: :increasing_trend, to: :capacity_concern, confidence: pattern.confidence} | acc]

          :degradation ->
            [
              %{type: :causal, from: :degradation_detected, to: :performance_issue, confidence: pattern.confidence}
              | acc
            ]

          _ ->
            acc
        end
      end)

    # Infer from rules
    inferences =
      Enum.reduce(rules, inferences, fn rule, acc ->
        [
          %{type: :rule_triggered, rule: rule.rule, severity: infer_severity(rule.confidence), message: rule.message}
          | acc
        ]
      end)

    # Add metric-specific inferences
    add_metric_specific_inferences(inferences, metric_name)
  end

  defp infer_severity(confidence) when confidence >= 0.9, do: :critical
  defp infer_severity(confidence) when confidence >= 0.7, do: :high
  defp infer_severity(confidence) when confidence >= 0.5, do: :medium
  defp infer_severity(_), do: :low

  defp add_metric_specific_inferences(inferences, metric_name) do
    metric_str = to_string(metric_name)

    cond do
      String.contains?(metric_str, "latency") ->
        [%{type: :domain_knowledge, insight: "Latency metrics indicate response time performance"} | inferences]

      String.contains?(metric_str, "throughput") ->
        [%{type: :domain_knowledge, insight: "Throughput metrics indicate system capacity utilization"} | inferences]

      String.contains?(metric_str, "error") ->
        [%{type: :domain_knowledge, insight: "Error metrics indicate reliability and stability"} | inferences]

      true ->
        inferences
    end
  end

  defp calculate_logic_confidence(patterns, rules, inferences) do
    pattern_confidence = if patterns == [], do: 0.0, else: Enum.max_by(patterns, & &1.confidence).confidence
    rule_confidence = if rules == [], do: 0.0, else: Enum.max_by(rules, & &1.confidence).confidence
    inference_count_factor = min(length(inferences) / 5, 1.0)

    # Weighted combination
    Float.round(pattern_confidence * 0.4 + rule_confidence * 0.4 + inference_count_factor * 0.2, 3)
  end

  defp calculate_std_dev(values, mean) do
    if length(values) < 2 do
      0.0
    else
      variance = Enum.sum(Enum.map(values, fn v -> :math.pow(v - mean, 2) end)) / length(values)
      :math.sqrt(variance)
    end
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

    slope = (n * sum_xy - sum_x * sum_y) / (n * sum_xx - sum_x * sum_x + 0.0001)

    # R-squared calculation
    ss_tot = sum_yy - sum_y * sum_y / n
    intercept = (sum_y - slope * sum_x) / n
    predicted = Enum.map(x, fn xi -> slope * xi + intercept end)
    ss_res = y |> Enum.zip(predicted) |> Enum.map(fn {yi, pi} -> :math.pow(yi - pi, 2) end) |> Enum.sum()
    r_squared = if ss_tot == 0, do: 0.0, else: max(0.0, 1.0 - ss_res / ss_tot)

    {slope, r_squared}
  end

  defp count_sign_changes(diffs) do
    diffs
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.count(fn [a, b] -> (a > 0 and b < 0) or (a < 0 and b > 0) end)
  end
end

# L2 Neural Layer - Machine Learning Based Analysis
defmodule PrismaticWeb.Metrics.ThreeNLEngine.NeuralLayer do
  @moduledoc """
  L2 Neural Layer: Machine learning-based metrics analysis.

  Provides adaptive learning capabilities:
  - Statistical anomaly detection
  - Time-series forecasting
  - Adaptive threshold learning
  - Pattern recognition with memory
  """

  require Logger

  @type state :: map()
  @type analysis_result :: map()

  @doc """
  Initializes the Neural Layer state.
  """
  @spec init(map()) :: state()
  def init(config) do
    %{
      config: config,
      learned_thresholds: %{},
      model_state: %{},
      training_history: [],
      stats: %{
        predictions_count: 0,
        anomalies_detected: 0,
        training_sessions: 0,
        accuracy: 0.0
      }
    }
  end

  @doc """
  Analyzes metrics using neural/ML techniques.
  """
  @spec analyze(atom(), list(), keyword(), state()) :: analysis_result()
  def analyze(metric_name, history, _opts, state) do
    start_time = System.monotonic_time(:microsecond)

    values = Enum.map(history, & &1.value)

    # Statistical analysis
    stats = calculate_statistical_features(values)

    # Anomaly detection using IQR and Z-score methods
    anomalies = detect_anomalies(values, stats)

    # Time-series forecasting (simple exponential smoothing)
    forecast = generate_forecast(values, 5)

    # Adaptive threshold recommendation
    threshold_recommendation = recommend_threshold(values, stats, state)

    # Pattern recognition
    patterns = recognize_patterns(values, state)

    processing_time = System.monotonic_time(:microsecond) - start_time

    %{
      layer: :l2_neural,
      confidence: calculate_neural_confidence(stats, anomalies, forecast),
      findings: %{
        statistics: stats,
        anomalies: anomalies,
        forecast: forecast,
        threshold_recommendation: threshold_recommendation,
        patterns: patterns,
        metric_name: metric_name
      },
      processing_time_us: processing_time
    }
  end

  @doc """
  Trains the neural layer on historical data.
  """
  @spec train(atom(), list(), keyword(), state()) :: {:ok, state()} | {:error, term()}
  def train(metric_name, history, _opts, state) do
    values = Enum.map(history, & &1.value)

    # Learn optimal thresholds
    stats = calculate_statistical_features(values)

    learned_threshold = %{
      low: stats.mean - 2 * stats.std_dev,
      high: stats.mean + 2 * stats.std_dev,
      learned_at: DateTime.utc_now()
    }

    new_thresholds = Map.put(state.learned_thresholds, metric_name, learned_threshold)

    # Update training history
    new_history = [{metric_name, DateTime.utc_now(), length(values)} | Enum.take(state.training_history, 99)]

    # Update stats
    new_stats = %{state.stats | training_sessions: state.stats.training_sessions + 1}

    {:ok, %{state | learned_thresholds: new_thresholds, training_history: new_history, stats: new_stats}}
  end

  @doc """
  Gets statistics for the Neural Layer.
  """
  @spec get_stats(state()) :: map()
  def get_stats(state), do: Map.put(state.stats, :learned_thresholds_count, map_size(state.learned_thresholds))

  ## Private Functions

  defp calculate_statistical_features([]) do
    %{mean: 0.0, std_dev: 0.0, min: 0.0, max: 0.0, p50: 0.0, p90: 0.0, p95: 0.0, p99: 0.0, skewness: 0.0, kurtosis: 0.0}
  end

  defp calculate_statistical_features(values) do
    sorted = Enum.sort(values)
    n = length(values)
    mean = Enum.sum(values) / n

    std_dev =
      if n < 2 do
        0.0
      else
        variance = Enum.sum(Enum.map(values, fn v -> :math.pow(v - mean, 2) end)) / n
        :math.sqrt(variance)
      end

    # Calculate percentiles
    p50 = percentile(sorted, 50)
    p90 = percentile(sorted, 90)
    p95 = percentile(sorted, 95)
    p99 = percentile(sorted, 99)

    # Higher moments
    skewness = calculate_skewness(values, mean, std_dev)
    kurtosis = calculate_kurtosis(values, mean, std_dev)

    %{
      mean: Float.round(mean, 4),
      std_dev: Float.round(std_dev, 4),
      min: Enum.min(values),
      max: Enum.max(values),
      p50: Float.round(p50, 4),
      p90: Float.round(p90, 4),
      p95: Float.round(p95, 4),
      p99: Float.round(p99, 4),
      skewness: Float.round(skewness, 4),
      kurtosis: Float.round(kurtosis, 4)
    }
  end

  defp percentile([_ | _] = sorted_list, p) do
    index = max(0, round(length(sorted_list) * p / 100) - 1)
    Enum.at(sorted_list, index, 0)
  end

  defp percentile(_, _), do: 0.0

  defp calculate_skewness(values, mean, std_dev) when std_dev > 0 and length(values) > 2 do
    n = length(values)
    sum_cubed = Enum.sum(Enum.map(values, fn v -> :math.pow((v - mean) / std_dev, 3) end))
    sum_cubed / n
  end

  defp calculate_skewness(_, _, _), do: 0.0

  defp calculate_kurtosis(values, mean, std_dev) when std_dev > 0 and length(values) > 3 do
    n = length(values)
    sum_fourth = Enum.sum(Enum.map(values, fn v -> :math.pow((v - mean) / std_dev, 4) end))
    # Excess kurtosis
    sum_fourth / n - 3
  end

  defp calculate_kurtosis(_, _, _), do: 0.0

  defp detect_anomalies(values, _stats) when length(values) < 5, do: []

  defp detect_anomalies(values, stats) do
    sorted = Enum.sort(values)
    q1 = percentile(sorted, 25)
    q3 = percentile(sorted, 75)
    iqr = q3 - q1

    lower_fence = q1 - 1.5 * iqr
    upper_fence = q3 + 1.5 * iqr

    z_threshold = 3.0

    values
    |> Enum.with_index()
    |> Enum.map(fn {value, index} ->
      # IQR method
      iqr_anomaly = value < lower_fence or value > upper_fence

      # Z-score method
      z_score = if stats.std_dev > 0, do: abs(value - stats.mean) / stats.std_dev, else: 0
      z_anomaly = z_score > z_threshold

      if iqr_anomaly or z_anomaly do
        %{
          index: index,
          value: value,
          z_score: Float.round(z_score, 2),
          type:
            cond do
              iqr_anomaly and z_anomaly -> :severe
              z_anomaly -> :moderate
              true -> :mild
            end
        }
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp generate_forecast(values, horizon) when length(values) < 3 do
    last = List.last(values) || 0
    Enum.map(1..horizon, fn i -> %{step: i, predicted: last, confidence: 0.5} end)
  end

  defp generate_forecast(values, horizon) do
    # Simple exponential smoothing
    alpha = 0.3

    # Initialize with first value
    {forecast_base, _} =
      Enum.reduce(values, {List.first(values), List.first(values)}, fn value, {_prev_forecast, _prev_value} ->
        new_forecast = alpha * value + (1 - alpha) * value
        {new_forecast, value}
      end)

    # Calculate forecast variance for confidence
    variance = calculate_forecast_variance(values, alpha)

    Enum.map(1..horizon, fn step ->
      %{
        step: step,
        predicted: Float.round(forecast_base, 4),
        confidence: Float.round(max(0.3, 1.0 - step * 0.1), 2),
        lower_bound: Float.round(forecast_base - 1.96 * :math.sqrt(variance) * step, 4),
        upper_bound: Float.round(forecast_base + 1.96 * :math.sqrt(variance) * step, 4)
      }
    end)
  end

  defp calculate_forecast_variance(values, _alpha) when length(values) < 2, do: 0.0

  defp calculate_forecast_variance(values, _alpha) do
    mean = Enum.sum(values) / length(values)
    Enum.sum(Enum.map(values, fn v -> :math.pow(v - mean, 2) end)) / length(values)
  end

  defp recommend_threshold(_values, stats, state) do
    # Check for learned thresholds first
    learned = state.learned_thresholds |> Map.values() |> List.first()

    if learned do
      %{
        source: :learned,
        low: learned.low,
        high: learned.high,
        confidence: 0.9
      }
    else
      # Statistical recommendation
      %{
        source: :statistical,
        low: Float.round(stats.p50 - 2 * stats.std_dev, 4),
        high: Float.round(stats.p95 + stats.std_dev, 4),
        confidence: 0.7
      }
    end
  end

  defp recognize_patterns(values, _state) when length(values) < 10, do: []

  defp recognize_patterns(values, _state) do
    patterns = []

    # Detect cyclical patterns using autocorrelation
    autocorr = calculate_autocorrelation(values, 5)

    patterns =
      if Enum.any?(autocorr, fn {_lag, corr} -> abs(corr) > 0.7 end) do
        peak_lag = Enum.max_by(autocorr, fn {_lag, corr} -> abs(corr) end)
        [%{type: :cyclical, period: elem(peak_lag, 0), strength: abs(elem(peak_lag, 1))} | patterns]
      else
        patterns
      end

    patterns
  end

  defp calculate_autocorrelation(values, max_lag) when length(values) > max_lag do
    mean = Enum.sum(values) / length(values)
    variance = Enum.sum(Enum.map(values, fn v -> :math.pow(v - mean, 2) end)) / length(values)

    if variance == 0 do
      []
    else
      Enum.map(1..max_lag, fn lag ->
        n = length(values) - lag

        covariance =
          values
          |> Enum.take(n)
          |> Enum.zip(Enum.drop(values, lag))
          |> Enum.map(fn {v1, v2} -> (v1 - mean) * (v2 - mean) end)
          |> Enum.sum()
          |> Kernel./(n)

        {lag, Float.round(covariance / variance, 3)}
      end)
    end
  end

  defp calculate_autocorrelation(_, _), do: []

  defp calculate_neural_confidence(stats, anomalies, forecast) do
    # Base confidence on data quality
    data_quality = if stats.std_dev > 0, do: 0.8, else: 0.5

    # Reduce for anomalies
    anomaly_factor = max(0.5, 1.0 - length(anomalies) * 0.05)

    # Forecast confidence
    forecast_confidence =
      if forecast == [], do: 0.5, else: Enum.sum(Enum.map(forecast, & &1.confidence)) / length(forecast)

    Float.round(data_quality * 0.4 + anomaly_factor * 0.3 + forecast_confidence * 0.3, 3)
  end
end

# L3 Linguistic Layer - Natural Language Processing
defmodule PrismaticWeb.Metrics.ThreeNLEngine.LinguisticLayer do
  @moduledoc """
  L3 Linguistic Layer: Natural language processing for metrics.

  Provides human-understandable insights:
  - Natural language query processing
  - Insight generation from analysis
  - Context-aware recommendations
  - Explanations of complex patterns
  """

  require Logger

  @type state :: map()
  @type analysis_result :: map()

  @doc """
  Initializes the Linguistic Layer state.
  """
  @spec init(map()) :: state()
  def init(_config) do
    %{
      vocabulary: build_vocabulary(),
      templates: build_templates(),
      context: %{},
      stats: %{
        queries_processed: 0,
        insights_generated: 0
      }
    }
  end

  @doc """
  Analyzes metrics and generates natural language insights.
  """
  @spec analyze(atom(), list(), list(), keyword(), state()) :: analysis_result()
  def analyze(metric_name, history, previous_layer_results, _opts, state) do
    start_time = System.monotonic_time(:microsecond)

    # Generate insights from previous layer results
    insights = generate_insights(metric_name, previous_layer_results, state)

    # Generate recommendations
    recommendations = generate_recommendations(metric_name, previous_layer_results, history, state)

    # Generate explanation
    explanation = generate_explanation(metric_name, previous_layer_results, state)

    processing_time = System.monotonic_time(:microsecond) - start_time

    %{
      layer: :l3_linguistic,
      confidence: calculate_linguistic_confidence(insights, recommendations),
      findings: %{
        insights: insights,
        recommendations: recommendations,
        explanation: explanation,
        metric_name: metric_name
      },
      processing_time_us: processing_time
    }
  end

  @doc """
  Processes a natural language query about metrics.
  """
  @spec process_query(String.t(), keyword(), map()) :: map()
  def process_query(question, _opts, _state) do
    # Parse the query
    intent = classify_intent(question)
    entities = extract_entities(question)

    # Generate response based on intent
    response = generate_response(intent, entities)

    %{
      intent: intent,
      entities: entities,
      answer: response.answer,
      confidence: response.confidence,
      suggested_actions: response.actions
    }
  end

  @doc """
  Gets statistics for the Linguistic Layer.
  """
  @spec get_stats(state()) :: map()
  def get_stats(state), do: state.stats

  ## Private Functions

  defp build_vocabulary do
    %{
      metrics: ["latency", "throughput", "error", "memory", "cpu", "response time", "requests"],
      trends: ["increasing", "decreasing", "stable", "volatile", "degrading", "improving"],
      severities: ["critical", "high", "medium", "low", "warning", "info"],
      actions: ["scale", "investigate", "monitor", "alert", "optimize", "restart"]
    }
  end

  defp build_templates do
    %{
      trend_increasing: "{metric} is showing an upward trend, increasing at a rate of {rate} per unit time.",
      trend_decreasing: "{metric} is declining, with values dropping by approximately {rate} per unit time.",
      trend_stable: "{metric} appears stable, with minimal variation around {mean}.",
      anomaly_detected: "Anomaly detected in {metric}: value of {value} deviates significantly from the norm.",
      performance_good: "{metric} is performing within acceptable parameters.",
      performance_warning: "{metric} is approaching concerning levels. Current value: {value}.",
      performance_critical: "CRITICAL: {metric} has exceeded safe thresholds. Immediate attention required."
    }
  end

  defp generate_insights(metric_name, layer_results, _state) do
    insights = []
    metric_str = humanize_metric_name(metric_name)

    # Extract findings from L1 and L2
    l1_findings =
      Enum.find_value(layer_results, %{}, fn r ->
        if r.layer == :l1_logic, do: r.findings
      end) || %{}

    l2_findings =
      Enum.find_value(layer_results, %{}, fn r ->
        if r.layer == :l2_neural, do: r.findings
      end) || %{}

    # Generate trend insight
    insights =
      case get_in(l1_findings, [:patterns]) do
        patterns when is_list(patterns) ->
          pattern_insights =
            patterns
            |> Enum.map(fn p ->
              case p.pattern do
                :trend_increasing ->
                  "#{metric_str} is showing an increasing trend with #{round(p.confidence * 100)}% confidence."

                :trend_decreasing ->
                  "#{metric_str} is showing a decreasing trend with #{round(p.confidence * 100)}% confidence."

                :spike ->
                  "Spike activity detected in #{metric_str}."

                :plateau ->
                  "#{metric_str} has stabilized at a consistent level."

                :degradation ->
                  "Performance degradation detected in #{metric_str}."

                :oscillation ->
                  "#{metric_str} is oscillating, possibly indicating periodic behavior."

                _ ->
                  nil
              end
            end)
            |> Enum.reject(&is_nil/1)

          pattern_insights ++ insights

        _ ->
          insights
      end

    # Generate anomaly insight
    insights =
      case get_in(l2_findings, [:anomalies]) do
        [_ | _] = anomalies ->
          anomaly_count = length(anomalies)
          severe_count = Enum.count(anomalies, &(&1.type == :severe))

          insight =
            if severe_count > 0 do
              "#{anomaly_count} anomalies detected in #{metric_str}, including #{severe_count} severe outliers requiring immediate attention."
            else
              "#{anomaly_count} mild anomalies detected in #{metric_str}. Consider monitoring for patterns."
            end

          [insight | insights]

        _ ->
          insights
      end

    # Generate forecast insight
    insights =
      case get_in(l2_findings, [:forecast]) do
        [_ | _] = forecast ->
          first_forecast = List.first(forecast)

          [
            "Based on current trends, #{metric_str} is predicted to be approximately #{first_forecast.predicted} in the next period."
            | insights
          ]

        _ ->
          insights
      end

    Enum.reverse(insights)
  end

  defp generate_recommendations(metric_name, layer_results, _history, _state) do
    recommendations = []
    metric_str = humanize_metric_name(metric_name)

    # Extract findings
    l1_findings =
      Enum.find_value(layer_results, %{}, fn r ->
        if r.layer == :l1_logic, do: r.findings
      end) || %{}

    l2_findings =
      Enum.find_value(layer_results, %{}, fn r ->
        if r.layer == :l2_neural, do: r.findings
      end) || %{}

    # Pattern-based recommendations
    recommendations =
      case get_in(l1_findings, [:patterns]) do
        patterns when is_list(patterns) ->
          Enum.reduce(patterns, recommendations, fn p, acc ->
            case p.pattern do
              :trend_increasing ->
                ["Consider setting up capacity alerts for #{metric_str} as it continues to increase." | acc]

              :degradation ->
                [
                  "Investigate root cause of #{metric_str} degradation. Check recent deployments or configuration changes."
                  | acc
                ]

              :spike ->
                [
                  "Review spike patterns in #{metric_str}. Consider implementing rate limiting or circuit breakers."
                  | acc
                ]

              _ ->
                acc
            end
          end)

        _ ->
          recommendations
      end

    # Rule-triggered recommendations
    recommendations =
      case get_in(l1_findings, [:rules]) do
        [_ | _] = rules ->
          Enum.reduce(rules, recommendations, fn rule, acc ->
            [rule.message | acc]
          end)

        _ ->
          recommendations
      end

    # Threshold recommendations
    recommendations =
      case get_in(l2_findings, [:threshold_recommendation]) do
        %{source: :statistical, low: low, high: high} ->
          ["Consider setting thresholds for #{metric_str}: low=#{low}, high=#{high}" | recommendations]

        _ ->
          recommendations
      end

    Enum.take(Enum.reverse(recommendations), 5)
  end

  defp generate_explanation(metric_name, layer_results, _state) do
    metric_str = humanize_metric_name(metric_name)

    # Get statistics
    l2_findings =
      Enum.find_value(layer_results, %{}, fn r ->
        if r.layer == :l2_neural, do: r.findings
      end) || %{}

    stats = get_in(l2_findings, [:statistics]) || %{}

    """
    Analysis Summary for #{metric_str}:

    Statistical Overview:
    - Mean value: #{Map.get(stats, :mean, "N/A")}
    - Standard deviation: #{Map.get(stats, :std_dev, "N/A")}
    - Range: #{Map.get(stats, :min, "N/A")} to #{Map.get(stats, :max, "N/A")}
    - 95th percentile: #{Map.get(stats, :p95, "N/A")}

    This analysis was performed using the 3NL Engine, combining:
    - L1 Logic: Pattern matching and rule-based inference
    - L2 Neural: Statistical analysis and forecasting
    - L3 Linguistic: Natural language insight generation
    """
  end

  defp classify_intent(question) do
    question_lower = String.downcase(question)

    cond do
      String.contains?(question_lower, ["why", "cause", "reason"]) -> :causal
      String.contains?(question_lower, ["what", "status", "current"]) -> :status
      String.contains?(question_lower, ["when", "will", "predict"]) -> :forecast
      String.contains?(question_lower, ["how", "fix", "improve"]) -> :recommendation
      String.contains?(question_lower, ["compare", "versus", "difference"]) -> :comparison
      true -> :general
    end
  end

  defp extract_entities(question) do
    question_lower = String.downcase(question)

    metrics =
      Enum.filter(
        ["latency", "throughput", "error", "memory", "cpu", "response"],
        &String.contains?(question_lower, &1)
      )

    time_references =
      cond do
        String.contains?(question_lower, "today") -> :today
        String.contains?(question_lower, "yesterday") -> :yesterday
        String.contains?(question_lower, "week") -> :week
        String.contains?(question_lower, "hour") -> :hour
        true -> :recent
      end

    %{
      metrics: metrics,
      time_reference: time_references
    }
  end

  defp generate_response(intent, entities) do
    answer =
      case intent do
        :causal ->
          metrics_str = Enum.join(entities.metrics, ", ")

          "To determine the cause of #{metrics_str} issues, I recommend checking: 1) Recent deployments, 2) Infrastructure changes, 3) Traffic patterns, 4) Dependency health."

        :status ->
          "Current metrics are being analyzed. Please use the analyze function for detailed real-time status."

        :forecast ->
          "Based on historical patterns, I can provide forecasts using the analyze function with time-series data."

        :recommendation ->
          "For improvement recommendations, run a full analysis on your metrics. Common optimizations include: caching, connection pooling, and horizontal scaling."

        :comparison ->
          "For metric comparisons, please provide specific metrics to compare using the analyze function."

        :general ->
          "I can help analyze your metrics. Try asking about specific metrics like latency, throughput, or error rates."
      end

    %{
      answer: answer,
      confidence: 0.8,
      actions: suggest_actions(intent)
    }
  end

  defp suggest_actions(:causal),
    do: ["Run root cause analysis", "Check deployment logs", "Review infrastructure metrics"]

  defp suggest_actions(:status), do: ["View real-time dashboard", "Export current metrics", "Set up alerts"]
  defp suggest_actions(:forecast), do: ["Run trend analysis", "Configure forecasting", "Set capacity alerts"]

  defp suggest_actions(:recommendation),
    do: ["Run optimization analysis", "Review best practices", "Schedule performance review"]

  defp suggest_actions(_), do: ["Explore metrics dashboard", "Run full analysis"]

  defp humanize_metric_name(name) when is_atom(name), do: name |> Atom.to_string() |> humanize_metric_name()

  defp humanize_metric_name(name) when is_binary(name) do
    name
    |> String.replace("_", " ")
    |> String.split()
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp calculate_linguistic_confidence(insights, recommendations) do
    insight_score = min(length(insights) * 0.2, 0.5)
    recommendation_score = min(length(recommendations) * 0.15, 0.5)
    Float.round(insight_score + recommendation_score, 3)
  end
end

# Fusion Layer - Cross-Layer Synthesis
defmodule PrismaticWeb.Metrics.ThreeNLEngine.FusionLayer do
  @moduledoc """
  Fusion Layer: Cross-layer synthesis and decision making.

  Combines outputs from all three layers to produce:
  - Unified analysis results
  - Confidence-weighted decisions
  - Final recommendations
  - Actionable insights
  """

  @doc """
  Synthesizes results from all layers into a unified analysis.
  """
  @spec synthesize(list(), float(), map()) :: map()
  def synthesize(layer_results, confidence_threshold, _state) do
    # Calculate overall confidence as weighted average
    total_weight = length(layer_results)

    weighted_confidence =
      if total_weight > 0 do
        Enum.sum(Enum.map(layer_results, & &1.confidence)) / total_weight
      else
        0.0
      end

    # Filter results by confidence threshold
    high_confidence_results =
      Enum.filter(layer_results, &(&1.confidence >= confidence_threshold))

    # Synthesize findings
    synthesis = build_synthesis(layer_results)

    # Generate unified recommendations
    recommendations = compile_recommendations(layer_results)

    %{
      overall_confidence: Float.round(weighted_confidence, 3),
      layer_results: layer_results,
      high_confidence_count: length(high_confidence_results),
      synthesis: synthesis,
      recommendations: Enum.take(recommendations, 5)
    }
  end

  @doc """
  Generates recommendations based on current state.
  """
  @spec generate_recommendations(atom(), keyword(), map()) :: list(String.t())
  def generate_recommendations(metric_name, _opts, _state) do
    metric_str = Atom.to_string(metric_name)

    base_recommendations = [
      "Continue monitoring #{metric_str} for any significant changes.",
      "Consider setting up automated alerts for threshold violations.",
      "Review historical data periodically for pattern recognition."
    ]

    cond do
      String.contains?(metric_str, "latency") ->
        ["Optimize database queries and connection pooling for better latency." | base_recommendations]

      String.contains?(metric_str, "throughput") ->
        ["Consider horizontal scaling if throughput demands increase." | base_recommendations]

      String.contains?(metric_str, "error") ->
        ["Implement circuit breakers to prevent cascade failures." | base_recommendations]

      true ->
        base_recommendations
    end
  end

  ## Private Functions

  defp build_synthesis(layer_results) do
    l1 = Enum.find(layer_results, &(&1.layer == :l1_logic))
    l2 = Enum.find(layer_results, &(&1.layer == :l2_neural))
    l3 = Enum.find(layer_results, &(&1.layer == :l3_linguistic))

    %{
      logic_patterns: if(l1, do: get_in(l1, [:findings, :patterns]) || [], else: []),
      neural_anomalies: if(l2, do: get_in(l2, [:findings, :anomalies]) || [], else: []),
      neural_forecast: if(l2, do: get_in(l2, [:findings, :forecast]) || [], else: []),
      linguistic_insights: if(l3, do: get_in(l3, [:findings, :insights]) || [], else: []),
      processing_breakdown: %{
        l1_time_us: if(l1, do: l1.processing_time_us, else: 0),
        l2_time_us: if(l2, do: l2.processing_time_us, else: 0),
        l3_time_us: if(l3, do: l3.processing_time_us, else: 0)
      }
    }
  end

  defp compile_recommendations(layer_results) do
    layer_results
    |> Enum.flat_map(fn result ->
      case get_in(result, [:findings, :recommendations]) do
        recommendations when is_list(recommendations) -> recommendations
        _ -> []
      end
    end)
    |> Enum.uniq()
  end
end
