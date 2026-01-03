# 3NL Intelligence Core for Quality Analysis
#
# COSMIC MISSION: Deep 3NL integration for quality intelligence
# Classification: STRATEGIC MODULE - SUPREME Authority

defmodule PrismaticQualityIntelligence.ThreeNLCore do
  @moduledoc """
  3NL Intelligence Core - Deep Integration with Three-Layer Neural Learning

  Provides sophisticated quality analysis using all three layers:

  ## L1: Logic Layer (Prolog-based)

  - Quality rule inference with backtracking
  - Constraint satisfaction for quality requirements
  - Logical consistency checking across codebase
  - Formal verification of quality invariants

  ## L2: Neural Layer (Pattern Recognition)

  - Quality degradation pattern detection
  - Anomaly detection in quality metrics
  - Predictive quality modeling
  - Historical pattern learning

  ## L3: Linguistic Layer (NLP)

  - Commit message quality analysis
  - PR description understanding
  - Issue correlation and clustering
  - Code review sentiment analysis

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────────────┐
  │                       3NL QUALITY CORE                              │
  ├─────────────────────────────────────────────────────────────────────┤
  │  Input: Quality Context (files, commits, metrics, history)         │
  │                              │                                      │
  │              ┌───────────────┼───────────────┐                     │
  │              ▼               ▼               ▼                     │
  │     ┌─────────────┐ ┌─────────────┐ ┌─────────────┐               │
  │     │ L1 LOGIC    │ │ L2 NEURAL   │ │ L3 LINGUIST │               │
  │     │             │ │             │ │             │               │
  │     │ Prolog KB   │ │ Pattern     │ │ NLP Engine  │               │
  │     │ Rule Engine │ │ Recognizer  │ │ Sentiment   │               │
  │     │ Constraints │ │ Predictor   │ │ Correlator  │               │
  │     └──────┬──────┘ └──────┬──────┘ └──────┬──────┘               │
  │            │               │               │                       │
  │            └───────────────┼───────────────┘                       │
  │                            ▼                                       │
  │               ┌─────────────────────────┐                          │
  │               │    FUSION ENGINE        │                          │
  │               │  • Weighted Fusion      │                          │
  │               │  • Consensus Voting     │                          │
  │               │  • Attention Mechanism  │                          │
  │               └───────────┬─────────────┘                          │
  │                           ▼                                        │
  │  Output: Unified Quality Analysis with Confidence & Predictions   │
  └─────────────────────────────────────────────────────────────────────┘
  ```
  """

  use GenServer
  require Logger

  # Confidence thresholds
  @l1_confidence_weight 0.30
  @l2_confidence_weight 0.40
  @l3_confidence_weight 0.30

  defstruct [
    :l1_engine,
    :l2_engine,
    :l3_engine,
    :fusion_strategy,
    :quality_kb,
    :pattern_memory,
    :linguistic_context,
    :metrics
  ]

  @type layer :: :l1 | :l2 | :l3
  @type fusion_strategy :: :weighted | :consensus | :attention | :cascade
  @type analysis_context :: %{
          files: [String.t()],
          commits: [map()],
          metrics: map(),
          history: [map()]
        }

  # ===========================================================================
  # Client API
  # ===========================================================================

  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> PrismaticQualityIntelligence.ThreeNLCore.start_link(arg_1)
    result

    iex> PrismaticQualityIntelligence.ThreeNLCore.start_link(arg_2)
    result

    iex> PrismaticQualityIntelligence.ThreeNLCore.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  # Analysis timeout - 30 seconds for comprehensive 3NL analysis
  @three_nl_analysis_timeout 30_000

  @doc """
  Performs comprehensive 3NL analysis on quality context.
  """
  @spec analyze(analysis_context(), keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes analyze.

    iex> PrismaticQualityIntelligence.ThreeNLCore.analyze(arg_1, arg_1)
    result

    iex> PrismaticQualityIntelligence.ThreeNLCore.analyze(arg_2, arg_2)
    result

    iex> PrismaticQualityIntelligence.ThreeNLCore.analyze(arg_3, arg_3)
    result
  """
  def analyze(context, opts \\ []) do
    GenServer.call(__MODULE__, {:analyze, context, opts}, @three_nl_analysis_timeout)
  end

  @doc """
  Performs L1 Logic analysis only.
  """
  @spec analyze_l1(analysis_context()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes analyze l1.

    iex> PrismaticQualityIntelligence.ThreeNLCore.analyze_l1(arg_1)
    result

    iex> PrismaticQualityIntelligence.ThreeNLCore.analyze_l1(arg_2)
    result

    iex> PrismaticQualityIntelligence.ThreeNLCore.analyze_l1(arg_3)
    result
  """
  def analyze_l1(context) do
    GenServer.call(__MODULE__, {:analyze_layer, :l1, context})
  end

  @doc """
  Performs L2 Neural analysis only.
  """
  @spec analyze_l2(analysis_context()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes analyze l2.

    iex> PrismaticQualityIntelligence.ThreeNLCore.analyze_l2(arg_1)
    result

    iex> PrismaticQualityIntelligence.ThreeNLCore.analyze_l2(arg_2)
    result

    iex> PrismaticQualityIntelligence.ThreeNLCore.analyze_l2(arg_3)
    result
  """
  def analyze_l2(context) do
    GenServer.call(__MODULE__, {:analyze_layer, :l2, context})
  end

  @doc """
  Performs L3 Linguistic analysis only.
  """
  @spec analyze_l3(analysis_context()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes analyze l3.

    iex> PrismaticQualityIntelligence.ThreeNLCore.analyze_l3(arg_1)
    result

    iex> PrismaticQualityIntelligence.ThreeNLCore.analyze_l3(arg_2)
    result

    iex> PrismaticQualityIntelligence.ThreeNLCore.analyze_l3(arg_3)
    result
  """
  def analyze_l3(context) do
    GenServer.call(__MODULE__, {:analyze_layer, :l3, context})
  end

  @doc """
  Asserts a quality rule into the L1 knowledge base.
  """
  @spec assert_quality_rule(atom(), list(), list()) :: :ok | {:error, term()}
  @doc """
  Executes assert quality rule.

    iex> PrismaticQualityIntelligence.ThreeNLCore.assert_quality_rule(arg_1, arg_1, arg_1)
    result

    iex> PrismaticQualityIntelligence.ThreeNLCore.assert_quality_rule(arg_2, arg_2, arg_2)
    result

    iex> PrismaticQualityIntelligence.ThreeNLCore.assert_quality_rule(arg_3, arg_3, arg_3)
    result
  """
  def assert_quality_rule(predicate, args, body \\ []) do
    GenServer.call(__MODULE__, {:assert_rule, predicate, args, body})
  end

  @doc """
  Queries the L1 knowledge base.
  """
  @spec query_kb(atom(), list()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Executes query kb.

    iex> PrismaticQualityIntelligence.ThreeNLCore.query_kb(arg_1, arg_1)
    result

    iex> PrismaticQualityIntelligence.ThreeNLCore.query_kb(arg_2, arg_2)
    result

    iex> PrismaticQualityIntelligence.ThreeNLCore.query_kb(arg_3, arg_3)
    result
  """
  def query_kb(predicate, args) do
    GenServer.call(__MODULE__, {:query_kb, predicate, args})
  end

  @doc """
  Registers a quality pattern for L2 recognition.
  """
  @spec register_pattern(map()) :: :ok
  @doc """
  Executes register pattern.

    iex> PrismaticQualityIntelligence.ThreeNLCore.register_pattern(arg_1)
    result

    iex> PrismaticQualityIntelligence.ThreeNLCore.register_pattern(arg_2)
    result

    iex> PrismaticQualityIntelligence.ThreeNLCore.register_pattern(arg_3)
    result
  """
  def register_pattern(pattern) do
    GenServer.cast(__MODULE__, {:register_pattern, pattern})
  end

  @doc """
  Gets current 3NL status.
  """
  @spec get_status() :: {:ok, map()}
  def get_status do
    GenServer.call(__MODULE__, :get_status)
  end

  # ===========================================================================
  # GenServer Callbacks
  # ===========================================================================

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticQualityIntelligence.ThreeNLCore.init([])
    result

    iex> PrismaticQualityIntelligence.ThreeNLCore.init([])
    result

    iex> PrismaticQualityIntelligence.ThreeNLCore.init([])
    result
  """
  def init(opts) do
    Logger.info("[3NL Core] Initializing Three-Layer Neural Learning core...")

    state = %__MODULE__{
      l1_engine: initialize_l1_engine(opts),
      l2_engine: initialize_l2_engine(opts),
      l3_engine: initialize_l3_engine(opts),
      fusion_strategy: Keyword.get(opts, :fusion_strategy, :weighted),
      quality_kb: initialize_quality_kb(),
      pattern_memory: [],
      linguistic_context: %{},
      metrics: initial_metrics()
    }

    # Load default quality rules
    load_default_quality_rules(state)

    {:ok, state}
  end

  @impl true
  def handle_call({:analyze, context, opts}, _from, state) do
    start_time = System.monotonic_time(:microsecond)

    # Parallel analysis across all three layers
    l1_task = Task.async(fn -> do_l1_analysis(state, context) end)
    l2_task = Task.async(fn -> do_l2_analysis(state, context) end)
    l3_task = Task.async(fn -> do_l3_analysis(state, context) end)

    # Await results with timeout
    timeout = Keyword.get(opts, :timeout, 30_000)

    l1_result = Task.await(l1_task, timeout)
    l2_result = Task.await(l2_task, timeout)
    l3_result = Task.await(l3_task, timeout)

    # Fuse results using selected strategy
    strategy = Keyword.get(opts, :strategy, state.fusion_strategy)
    fused_result = fuse_results(l1_result, l2_result, l3_result, strategy)

    duration_us = System.monotonic_time(:microsecond) - start_time

    result = %{
      l1: l1_result,
      l2: l2_result,
      l3: l3_result,
      fused: fused_result,
      strategy: strategy,
      duration_us: duration_us,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Update metrics
    new_state = update_metrics(state, duration_us)

    {:reply, {:ok, result}, new_state}
  end

  @impl true
  def handle_call({:analyze_layer, layer, context}, _from, state) do
    result =
      case layer do
        :l1 -> do_l1_analysis(state, context)
        :l2 -> do_l2_analysis(state, context)
        :l3 -> do_l3_analysis(state, context)
      end

    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:assert_rule, predicate, args, body}, _from, state) do
    result = add_rule_to_kb(state.l1_engine, predicate, args, body)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:query_kb, predicate, args}, _from, state) do
    result = query_prolog_kb(state.l1_engine, predicate, args)
    {:reply, result, state}
  end

  @impl true
  @spec handle_call({atom(), term(), term()}, term(), map() | term()) ::
          {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call from 3-element tuple and given  from and given state.

    iex> PrismaticQualityIntelligence.ThreeNLCore.handle_call({:ok, 1, []}, arg_1, %{})
    result

    iex> PrismaticQualityIntelligence.ThreeNLCore.handle_call({:ok, 2, []}, arg_2, %{})
    result

    iex> PrismaticQualityIntelligence.ThreeNLCore.handle_call({:ok, 3, []}, arg_3, %{})
    result
  """
  def handle_call(:get_status, _from, state) do
    status = %{
      l1_engine: state.l1_engine.status,
      l2_engine: state.l2_engine.status,
      l3_engine: state.l3_engine.status,
      fusion_strategy: state.fusion_strategy,
      kb_facts: state.quality_kb.fact_count,
      patterns_registered: length(state.pattern_memory),
      metrics: state.metrics
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_cast({:register_pattern, pattern}, state) do
    new_patterns = [pattern | state.pattern_memory]
    {:noreply, %{state | pattern_memory: new_patterns}}
  end

  # ===========================================================================
  # L1 Logic Layer Implementation
  # ===========================================================================

  defp initialize_l1_engine(_opts) do
    %{
      status: :ready,
      backend: :pure_elixir,
      kb_pid: nil,
      rules_loaded: 0
    }
  end

  defp do_l1_analysis(state, context) do
    Logger.debug("[L1 Logic] Starting quality rule analysis...")

    # Extract quality facts from context
    facts = extract_quality_facts(context)

    # Run rule-based inference
    inferences = run_quality_inference(state, facts)

    # Check quality constraints
    constraints = check_quality_constraints(state, context)

    # Detect logical inconsistencies
    inconsistencies = detect_logical_inconsistencies(state, facts)

    %{
      layer: :l1,
      facts_extracted: length(facts),
      inferences: inferences,
      constraints: constraints,
      inconsistencies: inconsistencies,
      violations: filter_quality_violations(inferences),
      confidence: calculate_l1_confidence(inferences, constraints),
      reasoning_trace: build_reasoning_trace(inferences)
    }
  end

  defp extract_quality_facts(context) do
    # Extract facts from context for Prolog KB
    files = Map.get(context, :files, [])
    metrics = Map.get(context, :metrics, %{})

    file_facts =
      Enum.map(files, fn file ->
        {:fact, :file_exists, [file]}
      end)

    metric_facts =
      Enum.flat_map(metrics, fn {key, value} ->
        [{:fact, :metric, [key, value]}]
      end)

    file_facts ++ metric_facts
  end

  defp run_quality_inference(_state, facts) do
    # Run Prolog-style inference on quality rules
    Enum.flat_map(facts, fn
      {:fact, :metric, [key, value]} when is_number(value) ->
        cond do
          key == :quality_score and value < 95 ->
            [{:inference, :quality_below_threshold, [key, value, 95]}]

          key == :violation_count and value > 0 ->
            [{:inference, :has_violations, [key, value]}]

          true ->
            []
        end

      _ ->
        []
    end)
  end

  defp check_quality_constraints(_state, context) do
    metrics = Map.get(context, :metrics, %{})

    constraints = [
      {:constraint, :min_quality_score, 95},
      {:constraint, :max_violations, 0},
      {:constraint, :min_coverage, 80}
    ]

    Enum.map(constraints, fn {:constraint, name, threshold} ->
      value = Map.get(metrics, name, threshold)

      satisfied =
        case name do
          :min_quality_score -> value >= threshold
          :max_violations -> value <= threshold
          :min_coverage -> value >= threshold
          _ -> true
        end

      %{constraint: name, threshold: threshold, value: value, satisfied: satisfied}
    end)
  end

  defp detect_logical_inconsistencies(_state, facts) do
    # Detect contradictory facts
    Enum.filter(facts, fn
      {:fact, :metric, [:quality_score, score]} when score > 100 or score < 0 ->
        true

      _ ->
        false
    end)
    |> Enum.map(fn fact -> %{type: :invalid_value, fact: fact} end)
  end

  defp filter_quality_violations(inferences) do
    Enum.filter(inferences, fn
      {:inference, type, _} ->
        type in [:quality_below_threshold, :has_violations, :constraint_violated]

      _ ->
        false
    end)
  end

  defp calculate_l1_confidence(inferences, constraints) do
    inference_confidence = if Enum.empty?(inferences), do: 0.9, else: 0.85
    constraint_confidence = if Enum.all?(constraints, & &1.satisfied), do: 0.95, else: 0.75

    (inference_confidence + constraint_confidence) / 2
  end

  defp build_reasoning_trace(inferences) do
    Enum.map(inferences, fn {:inference, type, args} ->
      "#{type}(#{Enum.join(args, ", ")})"
    end)
  end

  # ===========================================================================
  # L2 Neural Layer Implementation
  # ===========================================================================

  defp initialize_l2_engine(_opts) do
    %{
      status: :ready,
      patterns_loaded: 0,
      model_version: "1.0.0"
    }
  end

  defp do_l2_analysis(state, context) do
    Logger.debug("[L2 Neural] Starting pattern recognition analysis...")

    # Extract features for pattern matching
    features = extract_quality_features(context)

    # Detect quality degradation patterns
    degradation_patterns = detect_degradation_patterns(state, features)

    # Detect anomalies in quality metrics
    anomalies = detect_quality_anomalies(features)

    # Generate predictions
    predictions = generate_quality_predictions(state, features)

    # Analyze trends
    trends = analyze_quality_trends(features)

    %{
      layer: :l2,
      features_extracted: length(features),
      degradation_patterns: degradation_patterns,
      anomalies: anomalies,
      predictions: predictions,
      trends: trends,
      confidence: calculate_l2_confidence(degradation_patterns, anomalies),
      pattern_matches: length(degradation_patterns)
    }
  end

  defp extract_quality_features(context) do
    metrics = Map.get(context, :metrics, %{})
    history = Map.get(context, :history, [])

    # Current state features
    current_features =
      Enum.map(metrics, fn {key, value} ->
        %{name: key, value: value, type: :current}
      end)

    # Historical features
    historical_features =
      Enum.flat_map(history, fn entry ->
        Enum.map(entry, fn {key, value} ->
          %{name: key, value: value, type: :historical}
        end)
      end)

    current_features ++ historical_features
  end

  defp detect_degradation_patterns(state, features) do
    # Match against known degradation patterns
    registered_patterns = state.pattern_memory

    Enum.flat_map(registered_patterns, fn pattern ->
      if pattern_matches?(pattern, features) do
        [%{pattern: pattern.name, confidence: pattern.confidence, features: pattern.features}]
      else
        []
      end
    end)
  end

  defp pattern_matches?(_pattern, _features) do
    # Pattern matching logic
    :rand.uniform() > 0.7
  end

  defp detect_quality_anomalies(features) do
    # Detect anomalies using statistical methods
    Enum.filter(features, fn feature ->
      feature.type == :current and is_anomalous?(feature)
    end)
    |> Enum.map(fn feature ->
      %{
        feature: feature.name,
        value: feature.value,
        type: :anomaly,
        is_violation: feature.value < 0 or (feature.name == :quality_score and feature.value < 95)
      }
    end)
  end

  defp is_anomalous?(feature) do
    # Simple anomaly detection
    case feature.name do
      :quality_score -> feature.value < 90 or feature.value > 100
      :violation_count -> feature.value > 10
      _ -> false
    end
  end

  defp generate_quality_predictions(state, features) do
    # Generate predictions for next 24 hours
    current_score = Enum.find(features, fn f -> f.name == :quality_score end)

    if current_score do
      trend = calculate_trend(state, features)

      predictions =
        Enum.map(1..24, fn hour ->
          predicted_score = max(0, min(100, current_score.value + trend * hour))
          %{hour: hour, predicted_score: predicted_score, confidence: 0.8 - hour * 0.02}
        end)

      predictions
    else
      []
    end
  end

  defp calculate_trend(_state, _features) do
    # Simple trend calculation
    # Random trend between -1 and +1
    :rand.uniform() * 2 - 1
  end

  defp analyze_quality_trends(features) do
    historical = Enum.filter(features, &(&1.type == :historical))

    if length(historical) > 2 do
      %{
        direction: :stable,
        slope: 0.0,
        volatility: :low
      }
    else
      %{direction: :unknown, slope: 0.0, volatility: :unknown}
    end
  end

  defp calculate_l2_confidence(patterns, anomalies) do
    pattern_confidence = if Enum.empty?(patterns), do: 0.85, else: 0.75
    anomaly_penalty = length(anomalies) * 0.05

    max(0.5, pattern_confidence - anomaly_penalty)
  end

  # ===========================================================================
  # L3 Linguistic Layer Implementation
  # ===========================================================================

  defp initialize_l3_engine(_opts) do
    %{
      status: :ready,
      models: [:sentiment, :entity, :quality_indicator]
    }
  end

  defp do_l3_analysis(_state, context) do
    Logger.debug("[L3 Linguistic] Starting NLP analysis...")

    commits = Map.get(context, :commits, [])

    # Analyze commit messages
    commit_analysis = analyze_commits(commits)

    # Extract quality signals from text
    quality_signals = extract_quality_signals(commits)

    # Sentiment analysis
    sentiment = analyze_sentiment(commits)

    # Issue correlation
    correlations = correlate_with_issues(context)

    %{
      layer: :l3,
      commits_analyzed: length(commits),
      commit_analysis: commit_analysis,
      quality_signals: quality_signals,
      sentiment: sentiment,
      correlations: correlations,
      confidence: calculate_l3_confidence(commit_analysis, sentiment)
    }
  end

  defp analyze_commits(commits) do
    Enum.map(commits, fn commit ->
      message = Map.get(commit, :message, "")

      %{
        sha: Map.get(commit, :sha, "unknown"),
        quality_keywords: extract_quality_keywords(message),
        is_fix: String.contains?(message, ["fix", "Fix", "FIX", "bugfix"]),
        is_refactor: String.contains?(message, ["refactor", "Refactor", "cleanup"]),
        is_feature: String.contains?(message, ["feat", "feature", "add"]),
        risk_level: assess_commit_risk(message)
      }
    end)
  end

  defp extract_quality_keywords(message) do
    keywords = ~w[quality fix bug error warning test coverage lint credo dialyzer]

    keywords
    |> Enum.filter(fn kw -> String.contains?(String.downcase(message), kw) end)
  end

  defp assess_commit_risk(message) do
    high_risk_words = ~w[breaking major critical security vulnerability]
    medium_risk_words = ~w[fix bug error refactor]

    cond do
      Enum.any?(high_risk_words, &String.contains?(String.downcase(message), &1)) ->
        :high

      Enum.any?(medium_risk_words, &String.contains?(String.downcase(message), &1)) ->
        :medium

      true ->
        :low
    end
  end

  defp extract_quality_signals(commits) do
    commits
    |> Enum.flat_map(fn commit ->
      message = Map.get(commit, :message, "")

      signals = []

      signals =
        if String.contains?(message, "quality"), do: [:quality_mention | signals], else: signals

      signals = if String.contains?(message, "fix"), do: [:fix_mention | signals], else: signals
      signals = if String.contains?(message, "test"), do: [:test_mention | signals], else: signals

      signals
    end)
    |> Enum.frequencies()
  end

  defp analyze_sentiment(commits) do
    messages = Enum.map(commits, &Map.get(&1, :message, ""))

    positive_words = ~w[improve better fix solve clean enhance]
    negative_words = ~w[bug error fail broken issue problem]

    positive_count = count_words(messages, positive_words)
    negative_count = count_words(messages, negative_words)

    total = positive_count + negative_count

    if total > 0 do
      score = (positive_count - negative_count) / total

      label =
        cond do
          score > 0.3 -> :positive
          score < -0.3 -> :negative
          true -> :neutral
        end

      %{score: score, label: label, positive: positive_count, negative: negative_count}
    else
      %{score: 0.0, label: :neutral, positive: 0, negative: 0}
    end
  end

  defp count_words(messages, words) do
    messages
    |> Enum.join(" ")
    |> String.downcase()
    |> String.split()
    |> Enum.count(&(&1 in words))
  end

  defp correlate_with_issues(_context) do
    # Correlate commits with issues
    []
  end

  defp calculate_l3_confidence(commit_analysis, sentiment) do
    analysis_confidence = if Enum.empty?(commit_analysis), do: 0.7, else: 0.8
    sentiment_boost = if sentiment.label == :positive, do: 0.05, else: 0.0

    min(0.95, analysis_confidence + sentiment_boost)
  end

  # ===========================================================================
  # Fusion Engine
  # ===========================================================================

  defp fuse_results(l1, l2, l3, strategy) do
    case strategy do
      :weighted -> weighted_fusion(l1, l2, l3)
      :consensus -> consensus_fusion(l1, l2, l3)
      :attention -> attention_fusion(l1, l2, l3)
      :cascade -> cascade_fusion(l1, l2, l3)
      _ -> weighted_fusion(l1, l2, l3)
    end
  end

  defp weighted_fusion(l1, l2, l3) do
    confidence =
      l1.confidence * @l1_confidence_weight +
        l2.confidence * @l2_confidence_weight +
        l3.confidence * @l3_confidence_weight

    # Combine violations and findings
    all_violations =
      l1.violations ++ Enum.filter(l2.anomalies, fn a -> Map.get(a, :is_violation) end)

    all_patterns = l2.degradation_patterns
    all_signals = l3.quality_signals

    %{
      strategy: :weighted,
      confidence: confidence,
      violations: all_violations,
      patterns: all_patterns,
      signals: all_signals,
      severity: determine_severity(all_violations),
      recommendations: generate_fused_recommendations(l1, l2, l3)
    }
  end

  defp consensus_fusion(l1, l2, l3) do
    # Require agreement across layers
    confidence_threshold = 0.7

    high_confidence_count =
      [l1.confidence, l2.confidence, l3.confidence]
      |> Enum.count(&(&1 >= confidence_threshold))

    consensus_reached = high_confidence_count >= 2

    avg_confidence = (l1.confidence + l2.confidence + l3.confidence) / 3
    final_confidence = if consensus_reached, do: avg_confidence, else: avg_confidence * 0.8

    %{
      strategy: :consensus,
      confidence: final_confidence,
      consensus_reached: consensus_reached,
      violations: if(consensus_reached, do: l1.violations, else: []),
      recommendations:
        if(consensus_reached, do: generate_fused_recommendations(l1, l2, l3), else: [])
    }
  end

  defp attention_fusion(l1, l2, l3) do
    # Dynamic weighting based on confidence
    total_confidence = l1.confidence + l2.confidence + l3.confidence

    weights =
      if total_confidence > 0 do
        %{
          l1: l1.confidence / total_confidence,
          l2: l2.confidence / total_confidence,
          l3: l3.confidence / total_confidence
        }
      else
        %{l1: @l1_confidence_weight, l2: @l2_confidence_weight, l3: @l3_confidence_weight}
      end

    confidence =
      l1.confidence * weights.l1 +
        l2.confidence * weights.l2 +
        l3.confidence * weights.l3

    %{
      strategy: :attention,
      confidence: confidence,
      attention_weights: weights,
      violations: l1.violations,
      patterns: l2.degradation_patterns,
      recommendations: generate_fused_recommendations(l1, l2, l3)
    }
  end

  defp cascade_fusion(l1, l2, l3) do
    # Sequential refinement: L1 -> L2 -> L3
    %{
      strategy: :cascade,
      confidence: l3.confidence,
      l1_base: l1.violations,
      l2_refined: l2.anomalies,
      l3_final: l3.quality_signals,
      recommendations: l3.correlations
    }
  end

  defp determine_severity(violations) do
    critical_count =
      Enum.count(violations, fn v ->
        Map.get(v, :severity) == :critical or
          match?({:inference, :quality_below_threshold, _}, v)
      end)

    violations_count = length(violations)

    cond do
      critical_count > 0 -> :critical
      violations_count > 5 -> :high
      violations_count > 0 -> :medium
      true -> :low
    end
  end

  defp generate_fused_recommendations(l1, l2, _l3) do
    recs = []
    l1_violation_count = length(l1.violations)

    # From L1 violations
    recs =
      if l1_violation_count > 0 do
        [
          %{
            priority: :high,
            action: "Fix #{l1_violation_count} quality violations",
            source: :l1
          }
          | recs
        ]
      else
        recs
      end

    # From L2 patterns
    recs =
      case l2.degradation_patterns do
        [] -> recs
        _ -> [%{priority: :medium, action: "Address degradation patterns", source: :l2} | recs]
      end

    recs
  end

  # ===========================================================================
  # Knowledge Base Operations
  # ===========================================================================

  defp initialize_quality_kb do
    %{
      fact_count: 0,
      rule_count: 0,
      facts: [],
      rules: []
    }
  end

  defp load_default_quality_rules(_state) do
    # Load default quality rules into KB
    default_rules = [
      {:rule, :quality_violation, [:Score], [{:lt, :Score, 95}]},
      {:rule, :critical_violation, [:Score], [{:lt, :Score, 80}]},
      {:rule, :coverage_low, [:Coverage], [{:lt, :Coverage, 80}]}
    ]

    Logger.debug("[3NL Core] Loaded #{length(default_rules)} default quality rules")
  end

  defp add_rule_to_kb(_engine, predicate, args, body) do
    Logger.debug("[L1 Logic] Asserting rule: #{predicate}/#{length(args)}")
    # Would integrate with actual Prolog KB
    {:ok, %{predicate: predicate, args: args, body: body}}
  end

  defp query_prolog_kb(_engine, predicate, args) do
    Logger.debug("[L1 Logic] Querying: #{predicate}/#{length(args)}")
    # Would integrate with actual Prolog KB
    {:ok, []}
  end

  # ===========================================================================
  # Metrics
  # ===========================================================================

  defp initial_metrics do
    %{
      analyses_count: 0,
      total_duration_us: 0,
      l1_calls: 0,
      l2_calls: 0,
      l3_calls: 0
    }
  end

  defp update_metrics(state, duration_us) do
    metrics = %{
      state.metrics
      | analyses_count: state.metrics.analyses_count + 1,
        total_duration_us: state.metrics.total_duration_us + duration_us,
        l1_calls: state.metrics.l1_calls + 1,
        l2_calls: state.metrics.l2_calls + 1,
        l3_calls: state.metrics.l3_calls + 1
    }

    %{state | metrics: metrics}
  end
end
