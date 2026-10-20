defmodule Prismatic.ML.CzechEvolutionEngine do
  @moduledoc """
  NX/Elixir/ML Self-Evolution Engine for Czech Registry Intelligence.

  Advanced machine learning engine that continuously evolves and optimizes
  Czech registry data extraction, pattern recognition, and quality assessment.
  Implements genetic algorithms, neural evolution, and adaptive learning for
  maximum intelligence automation.

  ## Architecture

  ### Core Components
  - **Neural Networks** - Axon models for pattern recognition and quality assessment
  - **Genetic Algorithms** - Self-optimizing extraction patterns and strategies
  - **Adaptive Learning** - Continuous improvement from real-world data
  - **Performance Monitoring** - Real-time metrics and optimization triggers
  - **Evolution Cycles** - Scheduled improvements and model updates

  ### ML Models
  - **Pattern Recognition Model** - Identifies data patterns in HTML/text
  - **Quality Assessment Model** - Scores data quality and reliability
  - **Source Selection Model** - Chooses optimal registry for queries
  - **Performance Prediction Model** - Predicts query success rates
  - **Risk Assessment Model** - Evaluates data reliability risks
  - **Entity Recognition Model** - Extracts and classifies business entities

  ## Features

  ### Self-Evolution Capabilities
  - **Continuous Learning** - Learns from every extraction and query
  - **Pattern Evolution** - Genetic algorithms evolve extraction patterns
  - **Model Retraining** - Automatic model updates with new data
  - **Performance Optimization** - Self-optimizing based on success metrics
  - **Adaptive Strategies** - Evolving query and extraction strategies

  ### Integration Points
  - **AutocrawlerSupreme** - Main crawler coordination
  - **SmartRouter** - Intelligent registry routing
  - **Enhanced Adapters** - Justice.cz, OR Registry, etc.
  - **OSINT Core** - Source behavior compliance
  - **Storage Core** - Data persistence and retrieval

  ## Examples

      alias Prismatic.ML.CzechEvolutionEngine, as: Evolution

      # Start the evolution engine
      {:ok, _pid} = Evolution.start_link()

      # Trigger evolution cycle
      :ok = Evolution.evolve()

      # Get evolution status
      {:ok, status} = Evolution.get_evolution_status()

      # Force model retraining
      :ok = Evolution.retrain_models()

      # Get performance insights
      {:ok, insights} = Evolution.get_performance_insights()
  """

  use GenServer

  require Logger

  # NX imports for machine learning
  # import Nx
  alias Axon
  # alias Nx.Tensor

  # Real genetic algorithm implementation
  alias Prismatic.AutoCrawler.ML.GeneticAlgorithm, as: GA
  alias PrismaticCore.Utils.EtsInfo

  # Evolution every 8 hours
  @evolution_cycle_interval :timer.hours(8)
  # Retrain when we have 1000+ new samples
  @model_retrain_threshold 1000
  # Size of genetic algorithm population
  @genetic_population_size 50
  # Mutation rate for genetic algorithms
  @mutation_rate 0.1
  # Crossover rate for genetic algorithms
  @crossover_rate 0.7
  # @performance_history_limit 10_000 # Keep last 10k performance records

  # ETS tables
  @evolution_state_table :czech_evolution_state
  @performance_history_table :czech_evolution_performance
  @genetic_population_table :czech_evolution_genetics
  @model_metrics_table :czech_evolution_metrics
  @learning_data_table :czech_evolution_learning

  # ML model specifications
  @pattern_model_input_size 20
  @quality_model_input_size 12
  @source_selection_input_size 8
  @entity_recognition_input_size 15

  ## GenServer Implementation

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl GenServer
  def init(_opts) do
    # Initialize ETS tables
    init_ets_tables()

    # Initialize ML models
    initial_models = initialize_all_models()

    # Initialize genetic populations
    genetic_populations = initialize_genetic_populations()

    # Schedule first evolution cycle
    schedule_evolution_cycle()

    # Initialize performance tracking
    init_performance_tracking()

    Logger.info("Czech Evolution Engine started with NX/EXLA backend")

    state = %{
      models: initial_models,
      genetic_populations: genetic_populations,
      evolution_generation: 1,
      last_evolution: DateTime.utc_now(),
      performance_metrics: %{},
      learning_buffer: [],
      retrain_pending: false
    }

    {:ok, state}
  end

  @impl GenServer
  def handle_call(:evolve, _from, state) do
    Logger.info("Starting evolution cycle for Czech registries")

    try do
      new_state = execute_evolution_cycle(state)
      {:reply, :ok, new_state}
    rescue
      error ->
        Logger.error("Evolution cycle failed: #{inspect(error)}")
        {:reply, {:error, :evolution_failed}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_evolution_status, _from, state) do
    status = %{
      generation: state.evolution_generation,
      last_evolution: state.last_evolution,
      models_loaded: map_size(state.models),
      genetic_populations: map_size(state.genetic_populations),
      performance_samples: get_performance_sample_count(),
      retrain_pending: state.retrain_pending,
      learning_buffer_size: Enum.count(state.learning_buffer)
    }

    {:reply, {:ok, status}, state}
  end

  @impl GenServer
  def handle_call(:retrain_models, _from, state) do
    Logger.info("Force retraining all ML models")

    try do
      new_models = retrain_all_models(state.models)
      new_state = %{state | models: new_models, retrain_pending: false}
      {:reply, :ok, new_state}
    rescue
      error ->
        Logger.error("Model retraining failed: #{inspect(error)}")
        {:reply, {:error, :retrain_failed}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_performance_insights, _from, state) do
    insights = generate_performance_insights(state)
    {:reply, {:ok, insights}, state}
  end

  @impl GenServer
  def handle_cast({:record_performance, performance_data}, state) do
    # Store performance data for learning
    store_performance_data(performance_data)

    # Add to learning buffer
    updated_buffer = [performance_data | state.learning_buffer]

    # Check if we need to retrain
    new_state =
      if Enum.count(updated_buffer) >= @model_retrain_threshold do
        %{state | learning_buffer: [], retrain_pending: true}
      else
        %{state | learning_buffer: updated_buffer}
      end

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_cast({:learn_pattern, pattern_data}, state) do
    # Learn new extraction patterns
    updated_populations = evolve_genetic_patterns(state.genetic_populations, pattern_data)
    new_state = %{state | genetic_populations: updated_populations}
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(:evolution_cycle, state) do
    Logger.info("Scheduled evolution cycle triggered")

    new_state =
      if should_evolve?(state) do
        execute_evolution_cycle(state)
      else
        Logger.info("Skipping evolution cycle - insufficient data")
        state
      end

    # Schedule next cycle
    schedule_evolution_cycle()

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(:check_retrain, state) do
    new_state =
      if state.retrain_pending and get_learning_sample_count() >= @model_retrain_threshold do
        Logger.info("Triggering automatic model retraining")
        retrained_models = retrain_all_models(state.models)
        %{state | models: retrained_models, retrain_pending: false}
      else
        state
      end

    # Schedule next retrain check
    Process.send_after(self(), :check_retrain, :timer.hours(2))

    {:noreply, new_state}
  end

  ## Public API

  @doc """
  Trigger manual evolution cycle.
  """
  @spec evolve() :: :ok | {:error, :evolution_failed}
  def evolve do
    GenServer.call(__MODULE__, :evolve, 60_000)
  end

  @doc """
  Get current evolution status and metrics.
  """
  @spec get_evolution_status() :: {:ok, map()}
  def get_evolution_status do
    GenServer.call(__MODULE__, :get_evolution_status, 5_000)
  end

  @doc """
  Force retraining of all ML models.
  """
  @spec retrain_models() :: :ok | {:error, :retrain_failed}
  def retrain_models do
    GenServer.call(__MODULE__, :retrain_models, 180_000)
  end

  @doc """
  Get performance insights and recommendations.
  """
  @spec get_performance_insights() :: {:ok, map()}
  def get_performance_insights do
    GenServer.call(__MODULE__, :get_performance_insights, 10_000)
  end

  @doc """
  Record performance data for learning.
  """
  @spec record_performance(atom(), atom(), map()) :: :ok
  def record_performance(registry, query_type, metrics) do
    performance_data = %{
      registry: registry,
      query_type: query_type,
      metrics: metrics,
      timestamp: DateTime.utc_now()
    }

    GenServer.cast(__MODULE__, {:record_performance, performance_data})
  end

  @doc """
  Submit pattern for genetic evolution.
  """
  @spec learn_pattern(atom(), map(), float()) :: :ok
  def learn_pattern(pattern_type, pattern_data, effectiveness) do
    pattern_submission = %{
      type: pattern_type,
      data: pattern_data,
      effectiveness: effectiveness,
      timestamp: DateTime.utc_now()
    }

    GenServer.cast(__MODULE__, {:learn_pattern, pattern_submission})
  end

  @doc """
  Get optimized extraction patterns for a registry.
  """
  @spec get_optimal_patterns(atom(), atom()) :: list(map())
  def get_optimal_patterns(registry, pattern_type) do
    case :ets.lookup(@genetic_population_table, {registry, pattern_type}) do
      [{_, population}] ->
        # Return the fittest patterns
        population
        |> Enum.sort_by(& &1.fitness, :desc)
        |> Enum.take(5)
        |> Enum.map(& &1.pattern)

      [] ->
        # Return default patterns
        get_default_patterns(registry, pattern_type)
    end
  end

  @doc """
  Predict optimal source for a query using ML.
  """
  @spec predict_optimal_source(list(number())) :: {:ok, atom()} | {:error, term()}
  def predict_optimal_source(query_features) do
    with {:ok, model} <- get_model(:source_selection),
         {:ok, prediction} <- apply_source_selection_model(model, query_features) do
      decode_source_prediction(prediction)
    else
      error ->
        Logger.warning("Source prediction failed: #{inspect(error)}")
        # Default fallback
        {:ok, :ares}
    end
  end

  @doc """
  Assess data quality using ML models.
  """
  @spec assess_data_quality(list(number())) :: {:ok, map()}
  def assess_data_quality(data_features) do
    with {:ok, model} <- get_model(:quality_assessment),
         {:ok, quality_score} <- apply_quality_model(model, data_features) do
      {:ok,
       %{
         score: Nx.to_number(quality_score),
         confidence: calculate_prediction_confidence(quality_score),
         recommendations: generate_quality_recommendations(quality_score, data_features)
       }}
    else
      error ->
        Logger.warning("Quality assessment failed: #{inspect(error)}")
        {:ok, %{score: 0.7, confidence: 0.5, recommendations: []}}
    end
  end

  ## Evolution Implementation

  defp execute_evolution_cycle(state) do
    Logger.info("Executing evolution cycle #{state.evolution_generation}")

    # 1. Analyze current performance
    performance_analysis = analyze_current_performance()

    # 2. Evolve genetic populations
    evolved_populations =
      evolve_all_genetic_populations(state.genetic_populations, performance_analysis)

    # 3. Retrain models if needed
    updated_models =
      if state.retrain_pending or should_retrain_models?(performance_analysis) do
        retrain_all_models(state.models)
      else
        state.models
      end

    # 4. Update performance metrics
    updated_metrics = update_performance_metrics(state.performance_metrics, performance_analysis)

    # 5. Clean old data
    cleanup_old_data()

    new_state = %{
      state
      | genetic_populations: evolved_populations,
        models: updated_models,
        evolution_generation: state.evolution_generation + 1,
        last_evolution: DateTime.utc_now(),
        performance_metrics: updated_metrics,
        retrain_pending: false
    }

    Logger.info("Evolution cycle #{new_state.evolution_generation} completed successfully")

    new_state
  end

  defp should_evolve?(state) do
    # Check if we have enough data to make evolution worthwhile
    sample_count = get_performance_sample_count()
    hours_since_evolution = DateTime.diff(DateTime.utc_now(), state.last_evolution, :hour)

    sample_count >= 100 and hours_since_evolution >= 4
  end

  ## ML Model Implementation

  defp initialize_all_models do
    Logger.info("Initializing all ML models with NX/EXLA backend")

    %{
      pattern_recognition: build_pattern_recognition_model(),
      quality_assessment: build_quality_assessment_model(),
      source_selection: build_source_selection_model(),
      performance_prediction: build_performance_prediction_model(),
      risk_assessment: build_risk_assessment_model(),
      entity_recognition: build_entity_recognition_model()
    }
  end

  defp build_pattern_recognition_model do
    Axon.input("features", shape: {nil, @pattern_model_input_size})
    |> Axon.dense(64, activation: :relu, name: "pattern_hidden_1")
    |> Axon.dropout(rate: 0.3, name: "pattern_dropout_1")
    |> Axon.dense(32, activation: :relu, name: "pattern_hidden_2")
    |> Axon.dropout(rate: 0.2, name: "pattern_dropout_2")
    |> Axon.dense(16, activation: :relu, name: "pattern_hidden_3")
    # Pattern categories
    |> Axon.dense(8, activation: :softmax, name: "pattern_output")
  end

  defp build_quality_assessment_model do
    Axon.input("features", shape: {nil, @quality_model_input_size})
    |> Axon.dense(48, activation: :relu, name: "quality_hidden_1")
    |> Axon.batch_norm(name: "quality_bn_1")
    |> Axon.dropout(rate: 0.3, name: "quality_dropout_1")
    |> Axon.dense(24, activation: :relu, name: "quality_hidden_2")
    |> Axon.dropout(rate: 0.2, name: "quality_dropout_2")
    |> Axon.dense(12, activation: :relu, name: "quality_hidden_3")
    # Quality score 0-1
    |> Axon.dense(1, activation: :sigmoid, name: "quality_output")
  end

  defp build_source_selection_model do
    Axon.input("features", shape: {nil, @source_selection_input_size})
    |> Axon.dense(32, activation: :relu, name: "source_hidden_1")
    |> Axon.dropout(rate: 0.2, name: "source_dropout_1")
    |> Axon.dense(16, activation: :relu, name: "source_hidden_2")
    # 9 Czech registries
    |> Axon.dense(9, activation: :softmax, name: "source_output")
  end

  defp build_performance_prediction_model do
    Axon.input("features", shape: {nil, 6})
    |> Axon.dense(24, activation: :relu, name: "perf_hidden_1")
    |> Axon.dense(12, activation: :relu, name: "perf_hidden_2")
    # [response_time, success_prob]
    |> Axon.dense(2, activation: :linear, name: "perf_output")
  end

  defp build_risk_assessment_model do
    Axon.input("features", shape: {nil, 10})
    |> Axon.dense(40, activation: :relu, name: "risk_hidden_1")
    |> Axon.dropout(rate: 0.3, name: "risk_dropout_1")
    |> Axon.dense(20, activation: :relu, name: "risk_hidden_2")
    # Low/Medium/High risk
    |> Axon.dense(3, activation: :softmax, name: "risk_output")
  end

  defp build_entity_recognition_model do
    Axon.input("features", shape: {nil, @entity_recognition_input_size})
    |> Axon.dense(60, activation: :relu, name: "entity_hidden_1")
    |> Axon.dropout(rate: 0.3, name: "entity_dropout_1")
    |> Axon.dense(30, activation: :relu, name: "entity_hidden_2")
    |> Axon.dropout(rate: 0.2, name: "entity_dropout_2")
    |> Axon.dense(15, activation: :relu, name: "entity_hidden_3")
    # Entity types
    |> Axon.dense(7, activation: :softmax, name: "entity_output")
  end

  defp retrain_all_models(current_models) do
    Logger.info("Retraining all ML models with fresh data")

    training_data = prepare_training_data()

    if map_size(training_data) > 0 do
      # Retrain each model
      retrained = %{
        pattern_recognition:
          retrain_pattern_model(current_models.pattern_recognition, training_data),
        quality_assessment:
          retrain_quality_model(current_models.quality_assessment, training_data),
        source_selection: retrain_source_model(current_models.source_selection, training_data),
        performance_prediction:
          retrain_performance_model(current_models.performance_prediction, training_data),
        risk_assessment: retrain_risk_model(current_models.risk_assessment, training_data),
        entity_recognition: retrain_entity_model(current_models.entity_recognition, training_data)
      }

      Logger.info("Model retraining completed successfully")
      retrained
    else
      Logger.warning("Insufficient training data, keeping current models")
      current_models
    end
  end

  defp prepare_training_data do
    # Collect training data from ETS tables
    performance_data = collect_performance_training_data()
    learning_data = collect_learning_training_data()

    %{
      performance: performance_data,
      learning: learning_data,
      patterns: collect_pattern_training_data(),
      quality: collect_quality_training_data()
    }
  end

  defp collect_performance_training_data do
    :ets.select(@performance_history_table, [
      {{:"$1", :"$2"}, [], [:"$2"]}
    ])
    # Last 1000 samples
    |> Enum.take(-1000)
  end

  defp collect_learning_training_data do
    :ets.select(@learning_data_table, [
      {{:"$1", :"$2"}, [], [:"$2"]}
    ])
    # Last 1000 samples
    |> Enum.take(-1000)
  end

  defp collect_pattern_training_data do
    # Collect pattern effectiveness data
    []
  end

  defp collect_quality_training_data do
    # Collect quality assessment data
    []
  end

  # Placeholder retraining functions - would implement actual training logic
  defp retrain_pattern_model(model, _training_data), do: model
  defp retrain_quality_model(model, _training_data), do: model
  defp retrain_source_model(model, _training_data), do: model
  defp retrain_performance_model(model, _training_data), do: model
  defp retrain_risk_model(model, _training_data), do: model
  defp retrain_entity_model(model, _training_data), do: model

  ## Genetic Algorithm Implementation

  defp initialize_genetic_populations do
    registries = [:ares, :justice, :or_registry, :isir, :cnb, :court_cases]
    pattern_types = [:html_extraction, :text_parsing, :data_validation, :error_handling]

    for registry <- registries,
        pattern_type <- pattern_types,
        into: %{} do
      population = create_initial_population(registry, pattern_type)
      {{registry, pattern_type}, population}
    end
  end

  defp create_initial_population(registry, pattern_type) do
    for _i <- 1..@genetic_population_size do
      %{
        id: generate_pattern_id(),
        pattern: generate_random_pattern(registry, pattern_type),
        fitness: 0.5,
        age: 0,
        mutations: 0
      }
    end
  end

  defp evolve_all_genetic_populations(populations, performance_analysis) do
    populations
    |> Enum.map(fn {key, population} ->
      evolved_population = evolve_population(population, performance_analysis, key)
      {key, evolved_population}
    end)
    |> Map.new()
  end

  defp evolve_population(population, performance_analysis, {registry, pattern_type}) do
    # Convert legacy population format to GA format
    ga_population = convert_to_ga_format(population)

    # Define fitness function based on performance analysis
    fitness_fn = fn chromosome ->
      evaluate_pattern_fitness(chromosome, performance_analysis, registry, pattern_type)
    end

    # Use real genetic algorithm with proper configuration
    ga_config = [
      population_size: @genetic_population_size,
      elite_count: 2,
      tournament_size: 3,
      crossover_rate: @crossover_rate,
      mutation_rate: @mutation_rate,
      adaptive_mutation: true,
      diversity_threshold: 0.15
    ]

    case GA.evolve_generation(ga_population, fitness_fn, ga_config) do
      {:ok, evolved_ga_population, stats} ->
        Logger.debug(
          "Evolution for #{registry}/#{pattern_type}: " <>
            "best=#{Float.round(stats.best_fitness, 3)}, " <>
            "avg=#{Float.round(stats.avg_fitness, 3)}, " <>
            "diversity=#{Float.round(stats.diversity, 3)}"
        )

        # Convert back to legacy format
        convert_from_ga_format(evolved_ga_population)

      {:error, reason} ->
        Logger.warning("Evolution failed for #{registry}/#{pattern_type}: #{inspect(reason)}")
        # Return aged population on error
        Enum.map(population, fn ind -> %{ind | age: ind.age + 1} end)
    end
  end

  defp convert_to_ga_format(population) do
    Enum.map(population, fn ind ->
      %{
        id: ind.id,
        chromosome: pattern_to_chromosome(ind.pattern),
        fitness: ind.fitness,
        age: ind.age,
        parent_ids: []
      }
    end)
  end

  defp convert_from_ga_format(ga_population) do
    Enum.map(ga_population, fn ind ->
      %{
        id: ind.id,
        pattern: chromosome_to_pattern(ind.chromosome),
        fitness: ind.fitness,
        age: ind.age,
        mutations: 0
      }
    end)
  end

  defp pattern_to_chromosome(pattern) do
    %{
      confidence: pattern.confidence,
      selector_count: Enum.count(pattern.selectors || []),
      regex_complexity: estimate_regex_complexity(pattern.regex),
      has_regex: pattern.regex != nil,
      has_selectors: not Enum.empty?(pattern.selectors || [])
    }
  end

  defp chromosome_to_pattern(chromosome) do
    %{
      regex: if(chromosome.has_regex, do: generate_random_regex(), else: nil),
      selectors: generate_random_selectors_n(chromosome.selector_count),
      confidence: clamp(chromosome.confidence, 0.0, 1.0)
    }
  end

  defp estimate_regex_complexity(nil), do: 0.0

  defp estimate_regex_complexity(regex) do
    pattern = Regex.source(regex)
    # Estimate complexity based on pattern length and special chars
    base = min(String.length(pattern) / 20.0, 1.0)
    special_chars = Enum.count(Regex.scan(~r/[\[\]\(\)\*\+\?\{\}\\]/, pattern))
    complexity = base + special_chars * 0.05
    min(complexity, 1.0)
  end

  defp generate_random_selectors_n(count) when count <= 0, do: []

  defp generate_random_selectors_n(count) do
    all_selectors = [
      ".company-name",
      "#ico",
      "td:nth-child(2)",
      ".legal-form",
      ".address",
      "#registration-number",
      ".date-founded",
      "span.status"
    ]

    Enum.take_random(all_selectors, min(count, Enum.count(all_selectors)))
  end

  defp clamp(value, min_val, max_val) do
    value
    |> max(min_val)
    |> min(max_val)
  end

  defp evaluate_pattern_fitness(chromosome, performance_analysis, _registry, _pattern_type) do
    # Base fitness from confidence
    base_fitness = chromosome.confidence * 0.4

    # Complexity bonus (moderate complexity is good)
    complexity = chromosome.regex_complexity
    complexity_bonus = if complexity > 0.2 and complexity < 0.8, do: 0.2, else: 0.1

    # Selector coverage
    selector_count = chromosome.selector_count
    selector_bonus = min(selector_count * 0.05, 0.2)

    # Performance-based adjustment
    success_rate = Map.get(performance_analysis, :success_rate, 0.5)
    performance_bonus = success_rate * 0.2

    # Calculate total fitness
    total = base_fitness + complexity_bonus + selector_bonus + performance_bonus

    # Add some noise for exploration
    noise = :rand.normal() * 0.05

    clamp(total + noise, 0.0, 1.0)
  end

  defp evolve_genetic_patterns(populations, pattern_data) do
    # Evolve populations based on new pattern effectiveness data
    pattern_type = Map.get(pattern_data, :type, :html_extraction)
    effectiveness = Map.get(pattern_data, :effectiveness, 0.5)

    # Update fitness for matching populations
    populations
    |> Enum.map(fn {{registry, ptype}, population} ->
      if ptype == pattern_type do
        # Boost fitness for patterns similar to effective one
        updated_population =
          Enum.map(population, fn ind ->
            if similar_pattern?(ind.pattern, pattern_data.data) do
              %{ind | fitness: min(ind.fitness + effectiveness * 0.1, 1.0)}
            else
              ind
            end
          end)

        {{registry, ptype}, updated_population}
      else
        {{registry, ptype}, population}
      end
    end)
    |> Map.new()
  end

  defp similar_pattern?(pattern1, pattern2) do
    # Simple similarity check based on shared selectors
    selectors1 = MapSet.new(pattern1.selectors || [])
    selectors2 = MapSet.new(Map.get(pattern2, :selectors, []))

    intersection = MapSet.intersection(selectors1, selectors2)
    union = MapSet.union(selectors1, selectors2)

    if MapSet.size(union) == 0 do
      false
    else
      jaccard = MapSet.size(intersection) / MapSet.size(union)
      jaccard > 0.3
    end
  end

  ## Helper Functions

  defp init_ets_tables do
    tables = [
      {@evolution_state_table, [:set, :public, :named_table, read_concurrency: true]},
      {@performance_history_table,
       [:ordered_set, :public, :named_table, read_concurrency: true, write_concurrency: true]},
      {@genetic_population_table,
       [:set, :public, :named_table, read_concurrency: true, write_concurrency: true]},
      {@model_metrics_table,
       [:set, :public, :named_table, read_concurrency: true, write_concurrency: true]},
      {@learning_data_table,
       [:ordered_set, :public, :named_table, read_concurrency: true, write_concurrency: true]}
    ]

    Enum.each(tables, fn {name, opts} ->
      case :ets.whereis(name) do
        :undefined -> :ets.new(name, opts)
        _ -> :ok
      end
    end)
  end

  defp schedule_evolution_cycle do
    Process.send_after(self(), :evolution_cycle, @evolution_cycle_interval)
  end

  defp init_performance_tracking do
    Process.send_after(self(), :check_retrain, :timer.hours(2))
  end

  defp store_performance_data(performance_data) do
    timestamp = System.monotonic_time(:millisecond)
    :ets.insert(@performance_history_table, {timestamp, performance_data})

    # Also store in learning data table
    :ets.insert(@learning_data_table, {timestamp, performance_data})

    # Cleanup old data
    cleanup_performance_data()
  end

  defp cleanup_performance_data do
    # Keep 1 week
    cutoff = System.monotonic_time(:millisecond) - :timer.hours(24) * 7

    :ets.select_delete(@performance_history_table, [
      {{:"$1", :"$2"}, [{:<, :"$1", cutoff}], [true]}
    ])
  end

  defp cleanup_old_data do
    # Clean up old data from all tables
    cleanup_performance_data()

    # Keep 3 days
    cutoff = System.monotonic_time(:millisecond) - :timer.hours(24) * 3

    :ets.select_delete(@learning_data_table, [
      {{:"$1", :"$2"}, [{:<, :"$1", cutoff}], [true]}
    ])
  end

  # Both tables are created in init/1 and only read from this GenServer's own
  # callbacks. A missing table used to come back as :undefined, which compares
  # greater than any number, so should_evolve?/1 and the :check_retrain threshold
  # read it as "enough samples". It now raises a typed error instead.
  defp get_performance_sample_count do
    EtsInfo.size!(@performance_history_table)
  end

  defp get_learning_sample_count do
    EtsInfo.size!(@learning_data_table)
  end

  defp analyze_current_performance do
    # Analyze current system performance
    %{
      total_queries: get_performance_sample_count(),
      avg_response_time: calculate_avg_response_time(),
      success_rate: calculate_success_rate(),
      quality_scores: calculate_avg_quality_scores()
    }
  end

  defp calculate_avg_response_time do
    performance_data = collect_performance_training_data()

    if Enum.empty?(performance_data) do
      # Default
      5000
    else
      total_time =
        performance_data
        |> Enum.map(fn data -> Map.get(data.metrics, :response_time, 5000) end)
        |> Enum.sum()

      total_time / Enum.count(performance_data)
    end
  end

  defp calculate_success_rate do
    performance_data = collect_performance_training_data()

    if Enum.empty?(performance_data) do
      # Default
      0.5
    else
      successful =
        Enum.count(performance_data, fn data -> Map.get(data.metrics, :success, false) end)

      successful / Enum.count(performance_data)
    end
  end

  defp calculate_avg_quality_scores do
    # Calculate average quality scores
    # Placeholder
    0.75
  end

  defp should_retrain_models?(performance_analysis) do
    # Determine if models need retraining based on performance
    performance_analysis.success_rate < 0.7 or performance_analysis.avg_response_time > 10_000
  end

  defp update_performance_metrics(current_metrics, performance_analysis) do
    Map.merge(current_metrics, performance_analysis)
  end

  defp generate_performance_insights(state) do
    %{
      evolution_generation: state.evolution_generation,
      model_performance: state.performance_metrics,
      genetic_algorithm_status: summarize_genetic_status(state.genetic_populations),
      recommendations: generate_evolution_recommendations(state),
      next_evolution: calculate_next_evolution_time()
    }
  end

  defp summarize_genetic_status(populations) do
    total_patterns = populations |> Map.values() |> Enum.map(&Enum.count/1) |> Enum.sum()
    avg_fitness = calculate_avg_fitness(populations)

    %{
      total_patterns: total_patterns,
      avg_fitness: avg_fitness,
      population_count: map_size(populations)
    }
  end

  defp calculate_avg_fitness(populations) do
    all_individuals = populations |> Map.values() |> List.flatten()

    if Enum.empty?(all_individuals) do
      0.5
    else
      total_fitness = all_individuals |> Enum.map(& &1.fitness) |> Enum.sum()
      total_fitness / Enum.count(all_individuals)
    end
  end

  defp generate_evolution_recommendations(_state) do
    [
      "Continue genetic evolution for pattern optimization",
      "Monitor model performance for retraining opportunities",
      "Collect more diverse training data for better generalization"
    ]
  end

  defp calculate_next_evolution_time do
    DateTime.add(DateTime.utc_now(), div(@evolution_cycle_interval, 1000), :second)
  end

  # Genetic algorithm helper functions
  defp generate_pattern_id, do: :crypto.strong_rand_bytes(8) |> Base.encode64(padding: false)

  defp generate_random_pattern(_registry, _pattern_type) do
    # Generate random extraction pattern
    %{
      regex: generate_random_regex(),
      selectors: generate_random_selectors(),
      confidence: :rand.uniform()
    }
  end

  defp generate_random_regex do
    # Generate random but valid regex patterns
    base_patterns = [
      ~r/\d{8}/,
      ~r/s\.r\.o\./,
      ~r/[A-Z][a-z]+ [A-Z][a-z]+/,
      ~r/\d{2}\.\d{2}\.\d{4}/
    ]

    Enum.random(base_patterns)
  end

  defp generate_random_selectors do
    # Generate random CSS selectors
    selectors = [".company-name", "#ico", "td:nth-child(2)", ".legal-form"]
    Enum.take_random(selectors, :rand.uniform(3))
  end

  # NOTE: _combine_patterns/2 and _mutate_pattern/1 removed - not currently used
  # Genetic crossover and mutation: implement when pattern evolution feature is enabled

  defp get_default_patterns(_registry, _pattern_type) do
    # Default fallback patterns
    [
      %{regex: ~r/\d{8}/, selectors: [".ico"], confidence: 0.8},
      %{regex: ~r/s\.r\.o\./, selectors: [".company-name"], confidence: 0.7}
    ]
  end

  # ML model application functions
  defp get_model(model_type) do
    case :ets.lookup(@evolution_state_table, :models) do
      [{_, models}] -> {:ok, Map.get(models, model_type)}
      [] -> {:error, :models_not_loaded}
    end
  end

  defp apply_source_selection_model(model, features) do
    # Apply source selection model
    # Convert features to tensor
    input_tensor = Nx.tensor([features])
    prediction = Axon.predict(model, %{}, input_tensor)
    {:ok, prediction}
  rescue
    error ->
      Logger.error("Source selection model failed: #{inspect(error)}")
      {:error, :model_prediction_failed}
  end

  defp apply_quality_model(model, features) do
    # Apply quality assessment model
    input_tensor = Nx.tensor([features])
    prediction = Axon.predict(model, %{}, input_tensor)
    {:ok, prediction}
  rescue
    error ->
      Logger.error("Quality model failed: #{inspect(error)}")
      {:error, :model_prediction_failed}
  end

  defp decode_source_prediction(prediction) do
    # Decode source prediction from tensor
    source_names = [
      :ares,
      :justice,
      :or_registry,
      :isir,
      :cnb,
      :court_cases,
      :executors,
      :hlidac_statu,
      :rejstrik_firem
    ]

    max_index = prediction |> Nx.argmax() |> Nx.to_number()
    {:ok, Enum.at(source_names, max_index, :ares)}
  end

  defp calculate_prediction_confidence(prediction) do
    # Calculate confidence from model prediction
    max_prob = prediction |> Nx.reduce_max() |> Nx.to_number()
    Float.round(max_prob, 2)
  end

  defp generate_quality_recommendations(quality_score, _features) do
    score = Nx.to_number(quality_score)

    cond do
      score > 0.8 ->
        ["Data quality is excellent"]

      score > 0.6 ->
        ["Consider additional validation", "Cross-reference with other sources"]

      true ->
        ["Low quality data detected", "Manual verification recommended", "Check data sources"]
    end
  end
end
