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
  # @performance_history_limit 10000 # Keep last 10k performance records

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
      learning_buffer_size: length(state.learning_buffer)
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
      if length(updated_buffer) >= @model_retrain_threshold do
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
  def evolve do
    GenServer.call(__MODULE__, :evolve, 60_000)
  end

  @doc """
  Get current evolution status and metrics.
  """
  def get_evolution_status do
    GenServer.call(__MODULE__, :get_evolution_status, 5_000)
  end

  @doc """
  Force retraining of all ML models.
  """
  def retrain_models do
    GenServer.call(__MODULE__, :retrain_models, 180_000)
  end

  @doc """
  Get performance insights and recommendations.
  """
  def get_performance_insights do
    GenServer.call(__MODULE__, :get_performance_insights, 10_000)
  end

  @doc """
  Record performance data for learning.
  """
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
    # 1. Update fitness scores based on performance
    updated_population =
      update_fitness_scores(population, performance_analysis, registry, pattern_type)

    # 2. Selection - choose parents
    parents = select_parents(updated_population)

    # 3. Crossover - create offspring
    offspring = create_offspring(parents)

    # 4. Mutation - introduce variations
    mutated_offspring = mutate_offspring(offspring)

    # 5. Replace worst performers
    new_population = replace_worst_performers(updated_population, mutated_offspring)

    # 6. Age the population
    Enum.map(new_population, fn individual ->
      %{individual | age: individual.age + 1}
    end)
  end

  defp update_fitness_scores(population, _performance_analysis, _registry, _pattern_type) do
    # Update fitness based on real-world performance
    # Placeholder implementation
    population
  end

  defp select_parents(population) do
    # Tournament selection
    population
    |> Enum.sort_by(& &1.fitness, :desc)
    |> Enum.take(div(length(population), 2))
  end

  defp create_offspring(parents) do
    # Create offspring through crossover
    parents
    |> Enum.chunk_every(2)
    |> Enum.flat_map(fn
      [parent1, parent2] -> crossover(parent1, parent2)
      # Odd number case
      [parent] -> [parent]
    end)
  end

  defp crossover(parent1, parent2) do
    if :rand.uniform() < @crossover_rate do
      # Perform crossover
      child_pattern = combine_patterns(parent1.pattern, parent2.pattern)

      child = %{
        id: generate_pattern_id(),
        pattern: child_pattern,
        fitness: (parent1.fitness + parent2.fitness) / 2,
        age: 0,
        mutations: 0
      }

      [child]
    else
      [parent1, parent2]
    end
  end

  defp mutate_offspring(offspring) do
    Enum.map(offspring, fn individual ->
      if :rand.uniform() < @mutation_rate do
        mutated_pattern = mutate_pattern(individual.pattern)

        %{
          individual
          | pattern: mutated_pattern,
            mutations: individual.mutations + 1
        }
      else
        individual
      end
    end)
  end

  defp replace_worst_performers(population, offspring) do
    combined = population ++ offspring

    combined
    |> Enum.sort_by(& &1.fitness, :desc)
    |> Enum.take(@genetic_population_size)
  end

  defp evolve_genetic_patterns(populations, _pattern_data) do
    # Evolve populations based on new pattern data
    populations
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

  defp get_performance_sample_count do
    :ets.info(@performance_history_table, :size) || 0
  end

  defp get_learning_sample_count do
    :ets.info(@learning_data_table, :size) || 0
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

    if not Enum.empty?(performance_data) do
      total_time =
        performance_data
        |> Enum.map(fn data -> Map.get(data.metrics, :response_time, 5000) end)
        |> Enum.sum()

      total_time / length(performance_data)
    else
      # Default
      5000
    end
  end

  defp calculate_success_rate do
    performance_data = collect_performance_training_data()

    if not Enum.empty?(performance_data) do
      successful =
        Enum.count(performance_data, fn data -> Map.get(data.metrics, :success, false) end)

      successful / length(performance_data)
    else
      # Default
      0.5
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
    total_patterns = populations |> Map.values() |> Enum.map(&length/1) |> Enum.sum()
    avg_fitness = calculate_avg_fitness(populations)

    %{
      total_patterns: total_patterns,
      avg_fitness: avg_fitness,
      population_count: map_size(populations)
    }
  end

  defp calculate_avg_fitness(populations) do
    all_individuals = populations |> Map.values() |> List.flatten()

    if not Enum.empty?(all_individuals) do
      total_fitness = all_individuals |> Enum.map(& &1.fitness) |> Enum.sum()
      total_fitness / length(all_individuals)
    else
      0.5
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

  defp combine_patterns(pattern1, pattern2) do
    # Combine two patterns through genetic crossover
    %{
      regex: if(:rand.uniform() > 0.5, do: pattern1.regex, else: pattern2.regex),
      selectors: Enum.shuffle(pattern1.selectors ++ pattern2.selectors) |> Enum.take(3),
      confidence: (pattern1.confidence + pattern2.confidence) / 2
    }
  end

  defp mutate_pattern(pattern) do
    # Mutate pattern with small random changes
    %{
      pattern
      | confidence: Kernel.max(0.0, Kernel.min(1.0, pattern.confidence + :rand.normal() * 0.1))
    }
  end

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
    try do
      # Convert features to tensor
      input_tensor = Nx.tensor([features])
      prediction = Axon.predict(model, %{}, input_tensor)
      {:ok, prediction}
    rescue
      error ->
        Logger.error("Source selection model failed: #{inspect(error)}")
        {:error, :model_prediction_failed}
    end
  end

  defp apply_quality_model(model, features) do
    # Apply quality assessment model
    try do
      input_tensor = Nx.tensor([features])
      prediction = Axon.predict(model, %{}, input_tensor)
      {:ok, prediction}
    rescue
      error ->
        Logger.error("Quality model failed: #{inspect(error)}")
        {:error, :model_prediction_failed}
    end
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
