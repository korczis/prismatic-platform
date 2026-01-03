defmodule PrismaticOsintSources.Adapters.Czech.MLIntelligence do
  @moduledoc """
  ML-powered intelligent routing for Czech registry queries.

  This module provides machine learning-inspired query routing based on:
  - Query pattern analysis (IČO, DIČ, company names, person names)
  - Historical success patterns stored in ETS
  - Source confidence scoring with adaptive weights
  - Anomaly detection for unusual query patterns

  ## Architecture

  The module operates in three phases:
  1. **Feature Extraction** - Analyze query characteristics
  2. **Source Ranking** - Score sources based on query features and history
  3. **Confidence Calibration** - Apply anomaly detection and adjust confidence

  ## Usage

      alias PrismaticOsintSources.Adapters.Czech.MLIntelligence

      # Get ML-ranked sources for a query
      {:ok, ranked_sources} = MLIntelligence.route_query("28433203", strategy: :intelligent)

      # Analyze query features
      {:ok, features} = MLIntelligence.extract_features("ACME s.r.o.")

      # Get source confidence for specific query type
      {:ok, confidence} = MLIntelligence.source_confidence(:ares, :ico)

  ## Learning

  The module learns from query results via `record_outcome/3`:

      MLIntelligence.record_outcome("28433203", :ares, %{
        success: true,
        response_time: 234,
        result_count: 1
      })
  """

  use GenServer
  require Logger

  # ETS tables for ML state
  @feature_cache_table :ml_intel_feature_cache
  @history_table :ml_intel_history
  @weights_table :ml_intel_weights

  # Source configuration with base confidence
  @sources %{
    czech_ares: %{
      name: "ARES",
      base_confidence: 0.85,
      specialties: [:ico, :name, :vat],
      latency_weight: 0.9
    },
    czech_justice: %{
      name: "Justice.cz",
      base_confidence: 0.82,
      specialties: [:ico, :name, :person, :court_case],
      latency_weight: 0.85
    },
    czech_or: %{
      name: "OR Registry",
      base_confidence: 0.80,
      specialties: [:ico, :name],
      latency_weight: 0.88
    },
    czech_isir: %{
      name: "ISIR",
      base_confidence: 0.90,
      specialties: [:insolvency],
      latency_weight: 0.75
    },
    czech_cnb: %{
      name: "CNB",
      base_confidence: 0.88,
      specialties: [:vat, :financial],
      latency_weight: 0.80
    },
    czech_commercial_fallback: %{
      name: "Rejstrik Firem",
      base_confidence: 0.70,
      specialties: [:ico, :name],
      latency_weight: 0.92
    }
  }

  # Query type patterns
  @query_patterns %{
    ico: [~r/^\d{8}$/, ~r/^\d{2}\s*\d{3}\s*\d{3}$/],
    vat: [~r/^CZ\d{8,10}$/i, ~r/^DIČ:\s*CZ\d{8,10}$/i],
    insolvency: [~r/INS\s*\d+\/\d+/i, ~r/KSOS\s*\d+/i, ~r/insolven/i],
    court_case: [~r/\d+\s*[CSc]\s*\d+\/\d+/i, ~r/sp\.\s*zn\./i],
    person: [
      ~r/^[A-ZÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ][a-záčďéěíňóřšťúůýž]+\s+[A-ZÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ][a-záčďéěíňóřšťúůýž]+$/u
    ],
    company_name: [
      ~r/s\.r\.o\.$/i,
      ~r/a\.s\.$/i,
      ~r/v\.o\.s\.$/i,
      ~r/k\.s\.$/i,
      ~r/spol\.\s*s\s*r\.\s*o\./i
    ]
  }

  # Default weights for confidence calculation
  @default_weights %{
    base_confidence: 0.4,
    specialty_match: 0.25,
    historical_success: 0.2,
    latency_factor: 0.1,
    anomaly_penalty: 0.05
  }

  ## Client API

  @doc """
  Start the MLIntelligence GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> PrismaticOsintSources.Adapters.Czech.MLIntelligence.start_link(arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.MLIntelligence.start_link(arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.MLIntelligence.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Route a query using ML-powered source ranking.

  Returns a list of sources ranked by confidence and suitability.

  ## Options

    * `:strategy` - Routing strategy (:intelligent, :fastest, :reliable)
    * `:limit` - Maximum number of sources to return (default: 5)
    * `:min_confidence` - Minimum confidence threshold (default: 0.3)

  ## Examples

      {:ok, ranked} = MLIntelligence.route_query("28433203")
      # => {:ok, [%{source: :czech_ares, confidence: 0.92, recommended: true}, ...]}
  """
  @spec route_query(String.t(), keyword()) :: {:ok, list(map())}
  @doc """
  Executes route query.

    iex> PrismaticOsintSources.Adapters.Czech.MLIntelligence.route_query(arg_1, arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.MLIntelligence.route_query(arg_2, arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.MLIntelligence.route_query(arg_3, arg_3)
    result
  """
  def route_query(query, opts \\ []) do
    GenServer.call(__MODULE__, {:route_query, query, opts})
  end

  @doc """
  Extract features from a query for ML analysis.

  Returns a map of extracted features including query type, complexity, and patterns.
  """
  @spec extract_features(String.t()) :: {:ok, map()}
  @doc """
  Executes extract features.

    iex> PrismaticOsintSources.Adapters.Czech.MLIntelligence.extract_features(arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.MLIntelligence.extract_features(arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.MLIntelligence.extract_features(arg_3)
    result
  """
  def extract_features(query) do
    GenServer.call(__MODULE__, {:extract_features, query})
  end

  @doc """
  Get confidence score for a specific source and query type.
  """
  @spec source_confidence(atom(), atom()) :: {:ok, float()}
  @doc """
  Executes source confidence.

    iex> PrismaticOsintSources.Adapters.Czech.MLIntelligence.source_confidence(arg_1, arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.MLIntelligence.source_confidence(arg_2, arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.MLIntelligence.source_confidence(arg_3, arg_3)
    result
  """
  def source_confidence(source, query_type) do
    GenServer.call(__MODULE__, {:source_confidence, source, query_type})
  end

  @doc """
  Record the outcome of a query for learning.

  This feedback is used to adjust source rankings over time.
  """
  @spec record_outcome(String.t(), atom(), map()) :: :ok
  @doc """
  Executes record outcome.

    iex> PrismaticOsintSources.Adapters.Czech.MLIntelligence.record_outcome(arg_1, arg_1, arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.MLIntelligence.record_outcome(arg_2, arg_2, arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.MLIntelligence.record_outcome(arg_3, arg_3, arg_3)
    result
  """
  def record_outcome(query, source, outcome) do
    GenServer.cast(__MODULE__, {:record_outcome, query, source, outcome})
  end

  @doc """
  Get current ML weights for introspection.
  """
  @spec get_weights() :: {:ok, map()}
  def get_weights do
    GenServer.call(__MODULE__, :get_weights)
  end

  @doc """
  Reset learning history (for testing or recalibration).
  """
  @spec reset_learning() :: :ok
  def reset_learning do
    GenServer.call(__MODULE__, :reset_learning)
  end

  ## GenServer Callbacks

  @impl GenServer
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  opts.

    iex> PrismaticOsintSources.Adapters.Czech.MLIntelligence.init([])
    result

    iex> PrismaticOsintSources.Adapters.Czech.MLIntelligence.init([])
    result

    iex> PrismaticOsintSources.Adapters.Czech.MLIntelligence.init([])
    result
  """
  def init(_opts) do
    init_ets_tables()
    init_weights()

    Logger.info("[MLIntelligence] Initialized with #{map_size(@sources)} sources")

    {:ok,
     %{
       sources: @sources,
       patterns: @query_patterns,
       query_count: 0,
       learning_enabled: true
     }}
  end

  @impl GenServer
  def handle_call({:route_query, query, opts}, _from, state) do
    features = do_extract_features(query)
    ranked_sources = rank_sources(features, opts, state)

    {:reply, {:ok, ranked_sources}, %{state | query_count: state.query_count + 1}}
  end

  @impl GenServer
  def handle_call({:extract_features, query}, _from, state) do
    features = do_extract_features(query)
    {:reply, {:ok, features}, state}
  end

  @impl GenServer
  def handle_call({:source_confidence, source, query_type}, _from, state) do
    confidence = calculate_source_confidence(source, query_type, state)
    {:reply, {:ok, confidence}, state}
  end

  @impl GenServer
  @spec handle_call({atom(), term(), term()}, term(), map() | term()) ::
          {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call from 3-element tuple and given  from and given state.

    iex> PrismaticOsintSources.Adapters.Czech.MLIntelligence.handle_call({:ok, 1, []}, arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Czech.MLIntelligence.handle_call({:ok, 2, []}, arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Czech.MLIntelligence.handle_call({:ok, 3, []}, arg_3, %{})
    result
  """
  def handle_call(:get_weights, _from, state) do
    weights = get_current_weights()
    {:reply, {:ok, weights}, state}
  end

  @impl GenServer
  def handle_call(:reset_learning, _from, state) do
    :ets.delete_all_objects(@history_table)
    init_weights()
    {:reply, :ok, %{state | query_count: 0}}
  end

  @impl GenServer
  def handle_cast({:record_outcome, query, source, outcome}, state) do
    if state.learning_enabled do
      record_learning_outcome(query, source, outcome)
      maybe_update_weights(state)
    end

    {:noreply, state}
  end

  ## Private Functions

  defp init_ets_tables do
    tables = [
      {@feature_cache_table, [:set, :public, :named_table, read_concurrency: true]},
      {@history_table, [:bag, :public, :named_table, write_concurrency: true]},
      {@weights_table, [:set, :public, :named_table, read_concurrency: true]}
    ]

    Enum.each(tables, fn {name, opts} ->
      case :ets.whereis(name) do
        :undefined -> :ets.new(name, opts)
        _ -> :ok
      end
    end)
  end

  defp init_weights do
    :ets.insert(@weights_table, {:current_weights, @default_weights})
  end

  defp get_current_weights do
    case :ets.lookup(@weights_table, :current_weights) do
      [{:current_weights, weights}] -> weights
      [] -> @default_weights
    end
  end

  defp do_extract_features(query) when is_binary(query) do
    query = String.trim(query)

    %{
      query: query,
      length: String.length(query),
      query_type: detect_query_type(query),
      has_digits: String.match?(query, ~r/\d/),
      has_letters: String.match?(query, ~r/[a-zA-ZáčďéěíňóřšťúůýžÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ]/u),
      is_uppercase: query == String.upcase(query),
      word_count: query |> String.split() |> length(),
      complexity: calculate_complexity(query),
      patterns_matched: find_matching_patterns(query),
      normalized: normalize_query(query)
    }
  end

  defp detect_query_type(query) do
    cond do
      matches_pattern?(query, :ico) -> :ico
      matches_pattern?(query, :vat) -> :vat
      matches_pattern?(query, :insolvency) -> :insolvency
      matches_pattern?(query, :court_case) -> :court_case
      matches_pattern?(query, :person) -> :person
      matches_pattern?(query, :company_name) -> :company_name
      String.match?(query, ~r/^\d+$/) -> :numeric_id
      true -> :unknown
    end
  end

  defp matches_pattern?(query, pattern_type) do
    patterns = Map.get(@query_patterns, pattern_type, [])
    Enum.any?(patterns, &String.match?(query, &1))
  end

  defp find_matching_patterns(query) do
    @query_patterns
    |> Enum.filter(fn {_type, patterns} ->
      Enum.any?(patterns, &String.match?(query, &1))
    end)
    |> Enum.map(fn {type, _} -> type end)
  end

  defp calculate_complexity(query) do
    # Simple complexity score based on query characteristics
    base = 1.0

    modifiers = [
      {String.length(query) > 20, 0.2},
      {String.match?(query, ~r/\s/), 0.1},
      {String.match?(query, ~r/[^\w\s]/u), 0.15},
      {String.match?(query, ~r/\d.*[a-zA-Z]|[a-zA-Z].*\d/), 0.1}
    ]

    Enum.reduce(modifiers, base, fn
      {true, modifier}, acc -> acc + modifier
      {false, _}, acc -> acc
    end)
  end

  defp normalize_query(query) do
    query
    |> String.downcase()
    |> String.replace(~r/\s+/, " ")
    |> String.replace(~r/[^\w\s]/u, "")
    |> String.trim()
  end

  defp rank_sources(features, opts, state) do
    limit = Keyword.get(opts, :limit, 5)
    min_confidence = Keyword.get(opts, :min_confidence, 0.3)
    strategy = Keyword.get(opts, :strategy, :intelligent)

    state.sources
    |> Enum.map(fn {source_id, source_config} ->
      confidence = calculate_full_confidence(source_id, source_config, features, strategy)

      %{
        source: source_id,
        name: source_config.name,
        confidence: Float.round(confidence, 3),
        recommended: confidence >= 0.7,
        query_type: features.query_type,
        is_specialty: features.query_type in source_config.specialties
      }
    end)
    |> Enum.filter(&(&1.confidence >= min_confidence))
    |> Enum.sort_by(& &1.confidence, :desc)
    |> Enum.take(limit)
  end

  defp calculate_full_confidence(source_id, source_config, features, strategy) do
    weights = get_current_weights()

    # Base confidence from source configuration
    base = source_config.base_confidence * weights.base_confidence

    # Specialty match bonus
    specialty_bonus =
      if features.query_type in source_config.specialties do
        weights.specialty_match
      else
        0.0
      end

    # Historical success rate
    historical_rate = get_historical_success_rate(source_id, features.query_type)
    historical_factor = historical_rate * weights.historical_success

    # Strategy-specific adjustments
    strategy_factor =
      case strategy do
        :fastest -> source_config.latency_weight * weights.latency_factor
        :reliable -> weights.base_confidence * 0.1
        :intelligent -> weights.latency_factor * 0.5
        _ -> 0.0
      end

    # Anomaly detection penalty
    anomaly_penalty = detect_anomaly_penalty(features) * weights.anomaly_penalty

    # Calculate final confidence
    confidence = base + specialty_bonus + historical_factor + strategy_factor - anomaly_penalty

    # Clamp to valid range
    min(max(confidence, 0.0), 1.0)
  end

  defp calculate_source_confidence(source, query_type, state) do
    case Map.get(state.sources, source) do
      nil ->
        0.5

      source_config ->
        base = source_config.base_confidence

        specialty_bonus =
          if query_type in source_config.specialties do
            0.15
          else
            0.0
          end

        historical_rate = get_historical_success_rate(source, query_type)

        confidence = base + specialty_bonus + historical_rate * 0.2

        # Clamp to valid range
        min(max(confidence, 0.0), 1.0)
    end
  end

  defp get_historical_success_rate(source, query_type) do
    history =
      :ets.select(@history_table, [
        {{:"$1", :"$2", :"$3", :"$4"},
         [{:andalso, {:==, :"$2", source}, {:==, :"$3", query_type}}], [:"$4"]}
      ])

    case history do
      [] ->
        0.5

      outcomes ->
        successes = Enum.count(outcomes, & &1.success)
        successes / length(outcomes)
    end
  end

  defp detect_anomaly_penalty(features) do
    cond do
      # Very short queries might be errors
      features.length < 3 -> 0.3
      # Unknown query types get slight penalty
      features.query_type == :unknown -> 0.1
      # Very complex queries might need manual review
      features.complexity > 1.5 -> 0.05
      true -> 0.0
    end
  end

  defp record_learning_outcome(query, source, outcome) do
    features = do_extract_features(query)
    timestamp = System.monotonic_time(:millisecond)

    record = %{
      success: Map.get(outcome, :success, false),
      response_time: Map.get(outcome, :response_time, 0),
      result_count: Map.get(outcome, :result_count, 0),
      timestamp: timestamp
    }

    :ets.insert(@history_table, {timestamp, source, features.query_type, record})

    # Clean old records (keep last 24 hours)
    cutoff = timestamp - :timer.hours(24)

    :ets.select_delete(@history_table, [
      {{:"$1", :"$2", :"$3", :"$4"}, [{:<, :"$1", cutoff}], [true]}
    ])
  end

  defp maybe_update_weights(state) do
    # Update weights every 100 queries
    if rem(state.query_count, 100) == 0 do
      update_adaptive_weights()
    end
  end

  defp update_adaptive_weights do
    history_size = :ets.info(@history_table, :size)

    if history_size > 50 do
      # Calculate success rates per source
      all_history =
        :ets.select(@history_table, [
          {{:"$1", :"$2", :"$3", :"$4"}, [], [{{:"$2", :"$4"}}]}
        ])

      source_rates =
        all_history
        |> Enum.group_by(fn {source, _} -> source end, fn {_, outcome} -> outcome end)
        |> Enum.map(fn {source, outcomes} ->
          successes = Enum.count(outcomes, & &1.success)
          rate = successes / length(outcomes)
          {source, rate}
        end)

      avg_success_rate =
        if Enum.empty?(source_rates) do
          0.5
        else
          source_rates
          |> Enum.map(fn {_, rate} -> rate end)
          |> Enum.sum()
          |> Kernel./(length(source_rates))
        end

      # Adjust historical_success weight based on data quality
      current_weights = get_current_weights()

      new_weights =
        if avg_success_rate > 0.7 do
          # Good data quality, increase historical weight
          %{
            current_weights
            | historical_success: min(0.3, current_weights.historical_success + 0.02)
          }
        else
          current_weights
        end

      :ets.insert(@weights_table, {:current_weights, new_weights})

      Logger.debug("[MLIntelligence] Updated weights based on #{history_size} samples")
    end
  end
end
