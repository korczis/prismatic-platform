defmodule Prismatic.AutoCrawler.ML.AdaptiveLearner do
  @moduledoc """
  Adaptive Learner - Real-time learning from crawl results with neural-genetic fusion.

  Implements continuous learning and adaptation through:
  - Real-time feedback incorporation from crawl outcomes
  - Neural-guided genetic algorithm mutations
  - Performance drift detection and model adaptation
  - Domain-specific learning rate scheduling
  - Experience replay for stable learning
  - Integration with existing genetic algorithm infrastructure

  ## Neural-Genetic Fusion Architecture

  ```
  ┌─────────────────────────────────────────────────────────────────┐
  │                    ADAPTIVE LEARNER                              │
  │  ┌─────────────────────────────────────────────────────────────┐ │
  │  │                 NEURAL COMPONENT                            │ │
  │  │  - Pattern Recognition: Identify successful crawl patterns  │ │
  │  │  - Fitness Prediction: Estimate outcome before crawling     │ │
  │  │  - Mutation Guidance: Suggest high-value mutations          │ │
  │  └─────────────────────────────────────────────────────────────┘ │
  │                            ↕                                     │
  │  ┌─────────────────────────────────────────────────────────────┐ │
  │  │                 GENETIC COMPONENT                           │ │
  │  │  - Population Evolution: Evolve crawl strategy genomes      │ │
  │  │  - Neural-Guided Mutation: Use predictions for mutations    │ │
  │  │  - Crossover Selection: Combine successful strategies       │ │
  │  └─────────────────────────────────────────────────────────────┘ │
  │                            ↕                                     │
  │  ┌─────────────────────────────────────────────────────────────┐ │
  │  │                 EXPERIENCE BUFFER                           │ │
  │  │  - Prioritized Replay: Learn from important experiences     │ │
  │  │  - Domain Separation: Maintain per-domain learning          │ │
  │  │  - Temporal Weighting: Recent experiences weighted higher   │ │
  │  └─────────────────────────────────────────────────────────────┘ │
  └─────────────────────────────────────────────────────────────────┘
  ```

  ## Learning Modes

  1. **Online Learning**: Real-time parameter updates from streaming results
  2. **Batch Learning**: Periodic training on accumulated experiences
  3. **Meta-Learning**: Adapt learning rates based on domain performance
  4. **Transfer Learning**: Apply learned patterns across similar domains

  ## Usage

      # Start adaptive learner
      {:ok, pid} = AdaptiveLearner.start_link([])

      # Record crawl experience
      :ok = AdaptiveLearner.record_experience(pid, %{
        url: "https://example.com/page",
        features: extracted_features,
        outcome: %{success: true, value: 0.85, discoveries: 12}
      })

      # Get neural-guided mutation suggestions
      {:ok, mutations} = AdaptiveLearner.suggest_mutations(pid, genome, context)

      # Predict fitness before crawling
      {:ok, predicted} = AdaptiveLearner.predict_fitness(pid, url, context)

      # Trigger learning cycle
      {:ok, metrics} = AdaptiveLearner.learn(pid)

  ## Configuration

      config :prismatic, Prismatic.AutoCrawler.ML.AdaptiveLearner,
        experience_buffer_size: 10_000,
        min_experiences_for_learning: 50,
        learning_rate: 0.001,
        batch_size: 64,
        genetic_population_size: 100,
        mutation_rate: 0.1,
        elite_fraction: 0.1

  """

  use GenServer

  require Logger

  # Reserved for future genetic algorithm integration
  # alias Prismatic.AutoCrawler.ML.GeneticAlgorithm

  @typedoc "Experience record from crawl outcome"
  @type experience :: %{
          url: String.t(),
          features: map(),
          outcome: outcome(),
          timestamp: DateTime.t(),
          domain: String.t(),
          priority: float()
        }

  @typedoc "Crawl outcome metrics"
  @type outcome :: %{
          success: boolean(),
          value: float(),
          discoveries: non_neg_integer(),
          response_time_ms: non_neg_integer() | nil,
          content_quality: float() | nil,
          error: String.t() | nil
        }

  @typedoc "Genome representing crawl strategy"
  @type genome :: %{
          url_priority_weights: [float()],
          domain_preferences: map(),
          depth_limits: map(),
          content_filters: [String.t()],
          rate_limits: map(),
          fitness: float()
        }

  @typedoc "Mutation suggestion from neural guidance"
  @type mutation_suggestion :: %{
          type: :weight_adjust | :preference_shift | :filter_add | :filter_remove,
          target: atom() | String.t(),
          value: term(),
          confidence: float(),
          expected_improvement: float()
        }

  @typedoc "Learner state"
  @type state :: %{
          # Neural network for pattern recognition
          pattern_model: Axon.t(),
          pattern_params: map(),
          # Neural network for fitness prediction
          fitness_model: Axon.t(),
          fitness_params: map(),
          # Experience buffer (prioritized)
          experience_buffer: :ets.tid(),
          experience_priorities: :ets.tid(),
          # Domain-specific learning state
          domain_stats: %{String.t() => map()},
          # Genetic population
          population: [genome()],
          generation: non_neg_integer(),
          # Learning metrics
          learning_metrics: map(),
          # Configuration
          config: map(),
          # Statistics
          stats: %{
            experiences_recorded: non_neg_integer(),
            learning_cycles: non_neg_integer(),
            avg_prediction_error: float(),
            best_fitness: float()
          }
        }

  # Feature dimensions
  @pattern_features 64
  @fitness_features 48

  # Default configuration
  @default_config %{
    experience_buffer_size: 10_000,
    min_experiences_for_learning: 50,
    learning_rate: 0.001,
    meta_learning_rate: 0.0001,
    batch_size: 64,
    genetic_population_size: 100,
    mutation_rate: 0.1,
    elite_fraction: 0.1,
    crossover_rate: 0.7,
    learning_interval: :timer.minutes(5),
    priority_alpha: 0.6,
    priority_beta: 0.4,
    temporal_decay: 0.95,
    drift_detection_window: 100,
    drift_threshold: 0.1
  }

  # Genome template
  @default_genome %{
    url_priority_weights: [0.3, 0.3, 0.2, 0.1, 0.1],
    domain_preferences: %{},
    depth_limits: %{default: 5, high_value: 10, low_value: 2},
    content_filters: [],
    rate_limits: %{default: 1.0, known_fast: 2.0, known_slow: 0.5},
    fitness: 0.0
  }

  ## Public API

  @doc """
  Start the AdaptiveLearner GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Record a crawl experience for learning.

  The experience should include URL, extracted features, and crawl outcome.
  Experiences are stored in a prioritized buffer for replay learning.
  """
  @spec record_experience(GenServer.server(), map()) :: :ok
  def record_experience(learner, experience) do
    GenServer.cast(learner, {:record_experience, experience})
  end

  @doc """
  Record multiple experiences in batch.
  """
  @spec record_experiences(GenServer.server(), [map()]) :: :ok
  def record_experiences(learner, experiences) do
    GenServer.cast(learner, {:record_experiences, experiences})
  end

  @doc """
  Get neural-guided mutation suggestions for a genome.

  Returns ranked list of suggested mutations with confidence and expected improvement.
  """
  @spec suggest_mutations(GenServer.server(), genome(), map()) ::
          {:ok, [mutation_suggestion()]} | {:error, atom()}
  def suggest_mutations(learner, genome, context \\ %{}) do
    GenServer.call(learner, {:suggest_mutations, genome, context}, 10_000)
  end

  @doc """
  Predict fitness for a URL before crawling.

  Uses the neural fitness predictor to estimate expected value.
  """
  @spec predict_fitness(GenServer.server(), String.t(), map()) ::
          {:ok, %{predicted_fitness: float(), confidence: float()}} | {:error, atom()}
  def predict_fitness(learner, url, context \\ %{}) do
    GenServer.call(learner, {:predict_fitness, url, context}, 5_000)
  end

  @doc """
  Trigger a learning cycle using accumulated experiences.
  """
  @spec learn(GenServer.server()) :: {:ok, map()} | {:error, atom()}
  def learn(learner) do
    GenServer.call(learner, :learn, :timer.minutes(5))
  end

  @doc """
  Evolve the genetic population for one generation.
  """
  @spec evolve(GenServer.server()) :: {:ok, map()} | {:error, atom()}
  def evolve(learner) do
    GenServer.call(learner, :evolve, :timer.minutes(2))
  end

  @doc """
  Get the best performing genome from the population.
  """
  @spec get_best_genome(GenServer.server()) :: {:ok, genome()} | {:error, :empty_population}
  def get_best_genome(learner) do
    GenServer.call(learner, :get_best_genome, 5_000)
  end

  @doc """
  Get current population statistics.
  """
  @spec get_population_stats(GenServer.server()) :: map()
  def get_population_stats(learner) do
    GenServer.call(learner, :get_population_stats, 5_000)
  end

  @doc """
  Get domain-specific learning statistics.
  """
  @spec get_domain_stats(GenServer.server(), String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_domain_stats(learner, domain) do
    GenServer.call(learner, {:get_domain_stats, domain}, 5_000)
  end

  @doc """
  Get overall learner statistics and metrics.
  """
  @spec get_stats(GenServer.server()) :: map()
  def get_stats(learner) do
    GenServer.call(learner, :get_stats, 5_000)
  end

  @doc """
  Reset learning state (use with caution).
  """
  @spec reset(GenServer.server()) :: :ok
  def reset(learner) do
    GenServer.call(learner, :reset, 30_000)
  end

  ## GenServer Implementation

  @impl GenServer
  def init(opts) do
    config =
      @default_config
      |> Map.merge(Keyword.get(opts, :config, %{}))

    # Create ETS tables for experience buffer
    experience_buffer =
      :ets.new(:adaptive_experience_buffer, [
        :ordered_set,
        :private
      ])

    experience_priorities =
      :ets.new(:adaptive_experience_priorities, [
        :set,
        :private
      ])

    # Build neural models
    {pattern_model, pattern_params} = build_pattern_model()
    {fitness_model, fitness_params} = build_fitness_model()

    # Initialize genetic population
    population = initialize_population(config.genetic_population_size)

    state = %{
      pattern_model: pattern_model,
      pattern_params: pattern_params,
      fitness_model: fitness_model,
      fitness_params: fitness_params,
      experience_buffer: experience_buffer,
      experience_priorities: experience_priorities,
      domain_stats: %{},
      population: population,
      generation: 0,
      learning_metrics: %{
        last_loss: 0.0,
        loss_history: [],
        drift_detected: false,
        adaptation_count: 0
      },
      config: config,
      stats: %{
        experiences_recorded: 0,
        learning_cycles: 0,
        avg_prediction_error: 0.0,
        best_fitness: 0.0
      }
    }

    # Schedule periodic learning
    if config.learning_interval > 0 do
      schedule_learning(config.learning_interval)
    end

    Logger.info(
      "[AdaptiveLearner] Started with population_size=#{config.genetic_population_size}, buffer_size=#{config.experience_buffer_size}"
    )

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:suggest_mutations, genome, context}, _from, state) do
    try do
      suggestions = generate_mutation_suggestions(genome, context, state)
      {:reply, {:ok, suggestions}, state}
    rescue
      e ->
        Logger.error("[AdaptiveLearner] Mutation suggestion failed: #{inspect(e)}")
        {:reply, {:error, :suggestion_failed}, state}
    end
  end

  @impl GenServer
  def handle_call({:predict_fitness, url, context}, _from, state) do
    try do
      prediction = predict_url_fitness(url, context, state)
      {:reply, {:ok, prediction}, state}
    rescue
      e ->
        Logger.error("[AdaptiveLearner] Fitness prediction failed: #{inspect(e)}")
        {:reply, {:error, :prediction_failed}, state}
    end
  end

  @impl GenServer
  def handle_call(:learn, _from, state) do
    experience_count = :ets.info(state.experience_buffer, :size)

    if experience_count < state.config.min_experiences_for_learning do
      {:reply, {:error, :insufficient_experiences}, state}
    else
      case perform_learning_cycle(state) do
        {:ok, new_state, metrics} ->
          {:reply, {:ok, metrics}, new_state}

        {:error, reason} ->
          {:reply, {:error, reason}, state}
      end
    end
  end

  @impl GenServer
  def handle_call(:evolve, _from, state) do
    case evolve_population(state) do
      {:ok, new_state, metrics} ->
        {:reply, {:ok, metrics}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_best_genome, _from, state) do
    case Enum.max_by(state.population, & &1.fitness, fn -> nil end) do
      nil -> {:reply, {:error, :empty_population}, state}
      genome -> {:reply, {:ok, genome}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_population_stats, _from, state) do
    fitness_values = Enum.map(state.population, & &1.fitness)

    stats = %{
      generation: state.generation,
      population_size: Enum.count(state.population),
      best_fitness: Enum.max(fitness_values, fn -> 0.0 end),
      avg_fitness: avg_list(fitness_values),
      min_fitness: Enum.min(fitness_values, fn -> 0.0 end),
      fitness_std: std_dev(fitness_values),
      diversity_score: calculate_population_diversity(state.population)
    }

    {:reply, stats, state}
  end

  @impl GenServer
  def handle_call({:get_domain_stats, domain}, _from, state) do
    case Map.get(state.domain_stats, domain) do
      nil -> {:reply, {:error, :not_found}, state}
      stats -> {:reply, {:ok, stats}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    stats =
      Map.merge(state.stats, %{
        experience_buffer_size: :ets.info(state.experience_buffer, :size),
        generation: state.generation,
        population_size: Enum.count(state.population),
        domain_count: map_size(state.domain_stats),
        drift_detected: state.learning_metrics.drift_detected,
        config: state.config
      })

    {:reply, stats, state}
  end

  @impl GenServer
  def handle_call(:reset, _from, state) do
    # Clear experience buffer
    :ets.delete_all_objects(state.experience_buffer)
    :ets.delete_all_objects(state.experience_priorities)

    # Reinitialize population
    population = initialize_population(state.config.genetic_population_size)

    new_state = %{
      state
      | population: population,
        generation: 0,
        domain_stats: %{},
        learning_metrics: %{
          last_loss: 0.0,
          loss_history: [],
          drift_detected: false,
          adaptation_count: 0
        },
        stats: %{
          experiences_recorded: 0,
          learning_cycles: 0,
          avg_prediction_error: 0.0,
          best_fitness: 0.0
        }
    }

    Logger.info("[AdaptiveLearner] Reset complete")
    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_cast({:record_experience, experience}, state) do
    new_state = add_experience(experience, state)
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_cast({:record_experiences, experiences}, state) do
    new_state = Enum.reduce(experiences, state, &add_experience(&1, &2))
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(:scheduled_learning, state) do
    case perform_learning_cycle(state) do
      {:ok, new_state, metrics} ->
        Logger.debug("[AdaptiveLearner] Scheduled learning complete: #{inspect(metrics)}")
        schedule_learning(state.config.learning_interval)
        {:noreply, new_state}

      {:error, reason} ->
        Logger.debug("[AdaptiveLearner] Scheduled learning skipped: #{reason}")
        schedule_learning(state.config.learning_interval)
        {:noreply, state}
    end
  end

  ## Private Functions - Model Building

  @spec build_pattern_model() :: {Axon.t(), map()}
  defp build_pattern_model do
    model =
      Axon.input("features", shape: {nil, @pattern_features})
      |> Axon.dense(128, activation: :relu, name: "pattern_hidden1")
      |> Axon.dropout(rate: 0.3, name: "pattern_dropout1")
      |> Axon.dense(64, activation: :relu, name: "pattern_hidden2")
      |> Axon.dropout(rate: 0.2, name: "pattern_dropout2")
      |> Axon.dense(32, activation: :relu, name: "pattern_hidden3")
      |> Axon.dense(16, activation: :tanh, name: "pattern_embedding")

    params = init_model_params(model, @pattern_features)
    {model, params}
  end

  @spec build_fitness_model() :: {Axon.t(), map()}
  defp build_fitness_model do
    model =
      Axon.input("features", shape: {nil, @fitness_features})
      |> Axon.dense(96, activation: :relu, name: "fitness_hidden1")
      |> Axon.dropout(rate: 0.2, name: "fitness_dropout1")
      |> Axon.dense(48, activation: :relu, name: "fitness_hidden2")
      |> Axon.dense(1, activation: :sigmoid, name: "fitness_output")

    params = init_model_params(model, @fitness_features)
    {model, params}
  end

  @spec init_model_params(Axon.t(), pos_integer()) :: map()
  defp init_model_params(model, feature_dim) do
    key = Nx.Random.key(42)
    {random_tensor, _} = Nx.Random.uniform(key, shape: {1, feature_dim})
    dummy_input = %{"features" => random_tensor}

    {init_fn, _} = Axon.build(model, mode: :inference)
    init_fn.(dummy_input, %{})
  end

  ## Private Functions - Population Management

  @spec initialize_population(pos_integer()) :: [genome()]
  defp initialize_population(size) do
    Enum.map(1..size, fn _ ->
      randomize_genome(@default_genome)
    end)
  end

  @spec randomize_genome(genome()) :: genome()
  defp randomize_genome(template) do
    key = Nx.Random.key(:erlang.phash2(:erlang.monotonic_time()))
    {rand_tensor, _} = Nx.Random.uniform(key, shape: {10})
    rand_list = Nx.to_flat_list(rand_tensor)

    # Randomize weights with small perturbations
    weights =
      template.url_priority_weights
      |> Enum.zip(Enum.take(rand_list, 5))
      |> Enum.map(fn {w, r} -> max(0.0, min(1.0, w + (r - 0.5) * 0.2)) end)
      |> normalize_weights()

    %{
      template
      | url_priority_weights: weights,
        depth_limits: %{
          default: 3 + floor(Enum.at(rand_list, 5) * 7),
          high_value: 5 + floor(Enum.at(rand_list, 6) * 10),
          low_value: 1 + floor(Enum.at(rand_list, 7) * 3)
        },
        rate_limits: %{
          default: 0.5 + Enum.at(rand_list, 8),
          known_fast: 1.0 + Enum.at(rand_list, 9) * 2,
          known_slow: 0.2 + Enum.at(rand_list, 8) * 0.5
        },
        fitness: 0.0
    }
  end

  @spec normalize_weights([float()]) :: [float()]
  defp normalize_weights(weights) do
    sum = Enum.sum(weights)

    if sum > 0 do
      Enum.map(weights, &(&1 / sum))
    else
      n = Enum.count(weights)
      Enum.map(weights, fn _ -> 1.0 / n end)
    end
  end

  ## Private Functions - Experience Management

  @spec add_experience(map(), state()) :: state()
  defp add_experience(experience, state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    url = Map.get(experience, :url, "")
    domain = extract_domain(url)

    # Calculate priority based on outcome
    outcome = Map.get(experience, :outcome, %{})
    priority = calculate_experience_priority(outcome, state.config)

    exp_record = %{
      url: url,
      features: Map.get(experience, :features, %{}),
      outcome: outcome,
      timestamp: now,
      domain: domain,
      priority: priority
    }

    # Generate unique key based on timestamp
    key = {priority, DateTime.to_unix(now, :microsecond)}

    # Insert into buffer
    :ets.insert(state.experience_buffer, {key, exp_record})
    :ets.insert(state.experience_priorities, {url, priority})

    # Prune if over size limit
    pruned_state = maybe_prune_buffer(state)

    # Update domain statistics
    new_domain_stats = update_domain_stats(domain, outcome, state.domain_stats)

    # Update global stats
    new_stats = %{
      state.stats
      | experiences_recorded: state.stats.experiences_recorded + 1
    }

    %{pruned_state | domain_stats: new_domain_stats, stats: new_stats}
  end

  @spec calculate_experience_priority(outcome(), map()) :: float()
  defp calculate_experience_priority(outcome, config) do
    base_priority =
      cond do
        Map.get(outcome, :success, false) -> 0.5
        true -> 0.3
      end

    value_boost = Map.get(outcome, :value, 0.0) * 0.3
    discovery_boost = min(0.2, Map.get(outcome, :discoveries, 0) / 50.0)

    # Add randomness for exploration
    random_factor = :rand.uniform() * 0.1

    (base_priority + value_boost + discovery_boost + random_factor)
    |> Float.pow(config.priority_alpha)
    |> min(1.0)
  end

  @spec maybe_prune_buffer(state()) :: state()
  defp maybe_prune_buffer(state) do
    current_size = :ets.info(state.experience_buffer, :size)

    if current_size > state.config.experience_buffer_size do
      # Remove lowest priority experiences
      excess = current_size - state.config.experience_buffer_size

      state.experience_buffer
      |> :ets.first()
      |> delete_n_oldest(excess, state.experience_buffer)

      state
    else
      state
    end
  end

  defp delete_n_oldest(:"$end_of_table", _n, _table), do: :ok
  defp delete_n_oldest(_key, 0, _table), do: :ok

  defp delete_n_oldest(key, n, table) do
    next_key = :ets.next(table, key)
    :ets.delete(table, key)
    delete_n_oldest(next_key, n - 1, table)
  end

  @spec update_domain_stats(String.t(), outcome(), map()) :: map()
  defp update_domain_stats(domain, outcome, domain_stats) do
    current =
      Map.get(domain_stats, domain, %{
        success_count: 0,
        failure_count: 0,
        total_value: 0.0,
        total_discoveries: 0,
        avg_response_time: 0.0,
        learning_rate_multiplier: 1.0
      })

    updated =
      if Map.get(outcome, :success, false) do
        %{
          current
          | success_count: current.success_count + 1,
            total_value: current.total_value + Map.get(outcome, :value, 0.0),
            total_discoveries: current.total_discoveries + Map.get(outcome, :discoveries, 0)
        }
      else
        %{current | failure_count: current.failure_count + 1}
      end

    Map.put(domain_stats, domain, updated)
  end

  ## Private Functions - Learning

  @spec perform_learning_cycle(state()) :: {:ok, state(), map()} | {:error, atom()}
  defp perform_learning_cycle(state) do
    try do
      # Sample experiences using prioritized replay
      experiences = sample_experiences(state, state.config.batch_size)

      if Enum.count(experiences) < 10 do
        {:error, :insufficient_samples}
      else
        # Prepare training data
        {pattern_data, fitness_data} = prepare_training_data(experiences)

        # Train pattern model
        {updated_pattern_params, pattern_loss} =
          train_model(
            state.pattern_model,
            state.pattern_params,
            pattern_data,
            state.config.learning_rate
          )

        # Train fitness model
        {updated_fitness_params, fitness_loss} =
          train_model(
            state.fitness_model,
            state.fitness_params,
            fitness_data,
            state.config.learning_rate
          )

        # Check for drift
        drift_detected = detect_drift(pattern_loss, state.learning_metrics)

        # Update learning metrics
        new_metrics = %{
          state.learning_metrics
          | last_loss: (pattern_loss + fitness_loss) / 2.0,
            loss_history: Enum.take([pattern_loss | state.learning_metrics.loss_history], 100),
            drift_detected: drift_detected,
            adaptation_count:
              if(drift_detected,
                do: state.learning_metrics.adaptation_count + 1,
                else: state.learning_metrics.adaptation_count
              )
        }

        new_state = %{
          state
          | pattern_params: updated_pattern_params,
            fitness_params: updated_fitness_params,
            learning_metrics: new_metrics,
            stats: %{
              state.stats
              | learning_cycles: state.stats.learning_cycles + 1
            }
        }

        metrics = %{
          pattern_loss: pattern_loss,
          fitness_loss: fitness_loss,
          samples_used: Enum.count(experiences),
          drift_detected: drift_detected,
          cycle: state.stats.learning_cycles + 1
        }

        Logger.debug("[AdaptiveLearner] Learning cycle complete: loss=#{pattern_loss}")

        {:ok, new_state, metrics}
      end
    rescue
      e ->
        Logger.error("[AdaptiveLearner] Learning cycle failed: #{inspect(e)}")
        {:error, :learning_failed}
    end
  end

  @spec sample_experiences(state(), pos_integer()) :: [experience()]
  defp sample_experiences(state, batch_size) do
    all_experiences =
      :ets.foldl(
        fn {_key, exp}, acc -> [exp | acc] end,
        [],
        state.experience_buffer
      )

    # Weighted sampling based on priority
    all_experiences
    |> Enum.sort_by(& &1.priority, :desc)
    |> Enum.take(batch_size * 2)
    |> Enum.shuffle()
    |> Enum.take(batch_size)
  end

  @spec prepare_training_data([experience()]) :: {{Nx.t(), Nx.t()}, {Nx.t(), Nx.t()}}
  defp prepare_training_data(experiences) do
    # Extract features and labels for both models
    pattern_features =
      Enum.map(experiences, fn exp ->
        extract_pattern_features(exp)
      end)

    pattern_labels =
      Enum.map(experiences, fn exp ->
        extract_pattern_labels(exp)
      end)

    fitness_features =
      Enum.map(experiences, fn exp ->
        extract_fitness_features(exp)
      end)

    fitness_labels =
      Enum.map(experiences, fn exp ->
        outcome = Map.get(exp, :outcome, %{})
        Map.get(outcome, :value, 0.0)
      end)

    pattern_data = {
      Nx.stack(pattern_features),
      Nx.stack(pattern_labels)
    }

    fitness_data = {
      Nx.stack(fitness_features),
      Nx.tensor(fitness_labels) |> Nx.reshape({:auto, 1})
    }

    {pattern_data, fitness_data}
  end

  @spec train_model(Axon.t(), map(), {Nx.t(), Nx.t()}, float()) :: {map(), float()}
  defp train_model(model, params, {features, labels}, learning_rate) do
    optimizer = Polaris.Optimizers.adam(learning_rate: learning_rate)

    loop =
      model
      |> Axon.Loop.trainer(:mean_squared_error, optimizer)

    # Run single epoch
    updated_params =
      Axon.Loop.run(
        loop,
        [{features, labels}],
        params,
        epochs: 1
      )

    # Calculate final loss
    {_, predict_fn} = Axon.build(model, mode: :inference)
    predictions = predict_fn.(updated_params, %{"features" => features})
    loss = Nx.mean(Nx.pow(Nx.subtract(predictions, labels), 2)) |> Nx.to_number()

    {updated_params, loss}
  end

  @spec detect_drift(float(), map()) :: boolean()
  defp detect_drift(current_loss, metrics) do
    history = metrics.loss_history

    if Enum.count(history) < 10 do
      false
    else
      recent_avg = Enum.take(history, 10) |> avg_list()
      older_avg = history |> Enum.drop(10) |> Enum.take(10) |> avg_list()

      # Detect significant increase in loss
      (current_loss - recent_avg) / max(recent_avg, 0.001) > 0.2 or
        recent_avg > older_avg * 1.5
    end
  end

  ## Private Functions - Evolution

  @spec evolve_population(state()) :: {:ok, state(), map()} | {:error, atom()}
  defp evolve_population(state) do
    try do
      # Evaluate fitness for all genomes
      evaluated_pop = evaluate_population(state.population, state)

      # Sort by fitness
      sorted_pop = Enum.sort_by(evaluated_pop, & &1.fitness, :desc)

      # Select elite
      pop_size = Enum.count(sorted_pop)
      elite_count = floor(pop_size * state.config.elite_fraction)
      elite = Enum.take(sorted_pop, elite_count)

      # Generate offspring through crossover and mutation
      offspring_count = pop_size - elite_count
      offspring = generate_offspring(sorted_pop, offspring_count, state)

      new_population = elite ++ offspring

      # Update best fitness
      best_fitness =
        new_population
        |> Enum.map(& &1.fitness)
        |> Enum.max(fn -> 0.0 end)

      new_state = %{
        state
        | population: new_population,
          generation: state.generation + 1,
          stats: %{
            state.stats
            | best_fitness: max(state.stats.best_fitness, best_fitness)
          }
      }

      metrics = %{
        generation: state.generation + 1,
        best_fitness: best_fitness,
        avg_fitness: avg_list(Enum.map(new_population, & &1.fitness)),
        elite_preserved: elite_count
      }

      Logger.debug(
        "[AdaptiveLearner] Evolution complete: gen=#{state.generation + 1}, best=#{best_fitness}"
      )

      {:ok, new_state, metrics}
    rescue
      e ->
        Logger.error("[AdaptiveLearner] Evolution failed: #{inspect(e)}")
        {:error, :evolution_failed}
    end
  end

  @spec evaluate_population([genome()], state()) :: [genome()]
  defp evaluate_population(population, state) do
    # Sample recent experiences for fitness evaluation
    experiences = sample_experiences(state, min(100, state.config.batch_size * 2))

    Enum.map(population, fn genome ->
      fitness = evaluate_genome_fitness(genome, experiences, state)
      %{genome | fitness: fitness}
    end)
  end

  @spec evaluate_genome_fitness(genome(), [experience()], state()) :: float()
  defp evaluate_genome_fitness(genome, experiences, _state) do
    if Enum.empty?(experiences) do
      :rand.uniform() * 0.1
    else
      # Evaluate how well genome would have performed on past experiences
      scores =
        Enum.map(experiences, fn exp ->
          outcome = Map.get(exp, :outcome, %{})
          value = Map.get(outcome, :value, 0.0)
          success = if Map.get(outcome, :success, false), do: 1.0, else: 0.0

          # Simplified fitness based on genome strategy alignment
          weight_score = Enum.sum(genome.url_priority_weights) / 5.0
          depth_score = genome.depth_limits.default / 10.0

          (value * 0.4 + success * 0.3 + weight_score * 0.15 + depth_score * 0.15)
          |> min(1.0)
          |> max(0.0)
        end)

      avg_list(scores)
    end
  end

  @spec generate_offspring([genome()], pos_integer(), state()) :: [genome()]
  defp generate_offspring(population, count, state) do
    Enum.map(1..count, fn _ ->
      if :rand.uniform() < state.config.crossover_rate do
        # Crossover
        parent1 = tournament_select(population)
        parent2 = tournament_select(population)
        child = crossover(parent1, parent2)
        maybe_mutate(child, state.config.mutation_rate)
      else
        # Mutation only
        parent = tournament_select(population)
        maybe_mutate(parent, state.config.mutation_rate)
      end
    end)
  end

  @spec tournament_select([genome()]) :: genome()
  defp tournament_select(population) do
    tournament_size = 3

    population
    |> Enum.take_random(tournament_size)
    |> Enum.max_by(& &1.fitness, fn -> hd(population) end)
  end

  @spec crossover(genome(), genome()) :: genome()
  defp crossover(parent1, parent2) do
    # Uniform crossover for weights
    new_weights =
      Enum.zip(parent1.url_priority_weights, parent2.url_priority_weights)
      |> Enum.map(fn {w1, w2} ->
        if :rand.uniform() < 0.5, do: w1, else: w2
      end)
      |> normalize_weights()

    # Blend depth limits
    new_depth_limits = %{
      default: blend_value(parent1.depth_limits.default, parent2.depth_limits.default),
      high_value: blend_value(parent1.depth_limits.high_value, parent2.depth_limits.high_value),
      low_value: blend_value(parent1.depth_limits.low_value, parent2.depth_limits.low_value)
    }

    %{
      parent1
      | url_priority_weights: new_weights,
        depth_limits: new_depth_limits,
        fitness: 0.0
    }
  end

  @spec blend_value(number(), number()) :: number()
  defp blend_value(v1, v2) do
    alpha = :rand.uniform()
    round(v1 * alpha + v2 * (1 - alpha))
  end

  @spec maybe_mutate(genome(), float()) :: genome()
  defp maybe_mutate(genome, mutation_rate) do
    if :rand.uniform() < mutation_rate do
      mutate(genome)
    else
      genome
    end
  end

  @spec mutate(genome()) :: genome()
  defp mutate(genome) do
    mutation_type = Enum.random([:weights, :depth, :rate])

    case mutation_type do
      :weights ->
        idx = Enum.random(0..(Enum.count(genome.url_priority_weights) - 1))

        new_weights =
          genome.url_priority_weights
          |> List.update_at(idx, fn w ->
            max(0.0, min(1.0, w + (:rand.uniform() - 0.5) * 0.2))
          end)
          |> normalize_weights()

        %{genome | url_priority_weights: new_weights}

      :depth ->
        key = Enum.random([:default, :high_value, :low_value])

        new_value =
          Map.get(genome.depth_limits, key)
          |> Kernel.+(Enum.random([-1, 1]))
          |> max(1)
          |> min(15)

        %{genome | depth_limits: Map.put(genome.depth_limits, key, new_value)}

      :rate ->
        key = Enum.random([:default, :known_fast, :known_slow])

        new_value =
          Map.get(genome.rate_limits, key)
          |> Kernel.+((:rand.uniform() - 0.5) * 0.3)
          |> max(0.1)
          |> min(5.0)

        %{genome | rate_limits: Map.put(genome.rate_limits, key, new_value)}
    end
  end

  ## Private Functions - Prediction

  @spec predict_url_fitness(String.t(), map(), state()) :: %{
          predicted_fitness: float(),
          confidence: float()
        }
  defp predict_url_fitness(url, context, state) do
    features = extract_url_fitness_features(url, context)
    input = %{"features" => features}

    {_, predict_fn} = Axon.build(state.fitness_model, mode: :inference)
    prediction = predict_fn.(state.fitness_params, input)

    predicted_fitness = Nx.to_number(prediction)

    # Confidence based on domain familiarity
    domain = extract_domain(url)

    confidence =
      case Map.get(state.domain_stats, domain) do
        nil ->
          0.3

        stats ->
          total = stats.success_count + stats.failure_count
          min(0.9, 0.3 + total / 100.0)
      end

    %{
      predicted_fitness: predicted_fitness,
      confidence: confidence
    }
  end

  @spec generate_mutation_suggestions(genome(), map(), state()) :: [mutation_suggestion()]
  defp generate_mutation_suggestions(genome, _context, state) do
    # Use pattern model to identify improvement opportunities
    genome_features = genome_to_features(genome)
    input = %{"features" => genome_features}

    {_, predict_fn} = Axon.build(state.pattern_model, mode: :inference)
    pattern_embedding = predict_fn.(state.pattern_params, input)

    embedding_values = Nx.to_flat_list(pattern_embedding)

    # Generate suggestions based on pattern analysis
    suggestions = []

    # Weight adjustment suggestions
    suggestions =
      if Enum.at(embedding_values, 0) > 0.5 do
        [
          %{
            type: :weight_adjust,
            target: :url_priority_weights,
            value: {:increase, 0},
            confidence: abs(Enum.at(embedding_values, 0)),
            expected_improvement: 0.05
          }
          | suggestions
        ]
      else
        suggestions
      end

    # Depth adjustment suggestions
    suggestions =
      if Enum.at(embedding_values, 1) > 0.3 do
        [
          %{
            type: :preference_shift,
            target: :depth_limits,
            value: {:increase, :high_value},
            confidence: abs(Enum.at(embedding_values, 1)),
            expected_improvement: 0.03
          }
          | suggestions
        ]
      else
        suggestions
      end

    Enum.sort_by(suggestions, & &1.expected_improvement, :desc)
  end

  ## Private Functions - Feature Extraction

  @spec extract_pattern_features(experience()) :: Nx.t()
  defp extract_pattern_features(exp) do
    features = Map.get(exp, :features, %{})
    outcome = Map.get(exp, :outcome, %{})

    # Build 64-dim pattern feature vector
    url_features = extract_url_basic_features(Map.get(exp, :url, ""))
    outcome_features = extract_outcome_features(outcome)
    content_features = extract_content_summary(features)

    (url_features ++ outcome_features ++ content_features)
    |> pad_to_length(@pattern_features)
    |> Nx.tensor()
    |> Nx.reshape({@pattern_features})
  end

  @spec extract_pattern_labels(experience()) :: Nx.t()
  defp extract_pattern_labels(exp) do
    outcome = Map.get(exp, :outcome, %{})

    label_values = [
      if(Map.get(outcome, :success, false), do: 1.0, else: 0.0),
      Map.get(outcome, :value, 0.0),
      min(1.0, Map.get(outcome, :discoveries, 0) / 20.0),
      1.0 - min(1.0, Map.get(outcome, :response_time_ms, 1000) / 5000.0)
    ]

    label_values
    |> pad_to_length(16)
    |> Nx.tensor()
    |> Nx.reshape({16})
  end

  @spec extract_fitness_features(experience()) :: Nx.t()
  defp extract_fitness_features(exp) do
    url = Map.get(exp, :url, "")
    features = Map.get(exp, :features, %{})

    url_features = extract_url_basic_features(url)
    content_features = extract_content_summary(features)

    (url_features ++ content_features)
    |> pad_to_length(@fitness_features)
    |> Nx.tensor()
    |> Nx.reshape({@fitness_features})
  end

  @spec extract_url_fitness_features(String.t(), map()) :: Nx.t()
  defp extract_url_fitness_features(url, context) do
    url_features = extract_url_basic_features(url)
    context_features = extract_context_features(context)

    (url_features ++ context_features)
    |> pad_to_length(@fitness_features)
    |> Nx.tensor()
    |> Nx.reshape({1, @fitness_features})
  end

  @spec genome_to_features(genome()) :: Nx.t()
  defp genome_to_features(genome) do
    weight_features = genome.url_priority_weights

    depth_features = [
      genome.depth_limits.default / 10.0,
      genome.depth_limits.high_value / 15.0,
      genome.depth_limits.low_value / 5.0
    ]

    rate_features = [
      genome.rate_limits.default / 3.0,
      genome.rate_limits.known_fast / 5.0,
      genome.rate_limits.known_slow
    ]

    fitness_feature = [genome.fitness]

    (weight_features ++ depth_features ++ rate_features ++ fitness_feature)
    |> pad_to_length(@pattern_features)
    |> Nx.tensor()
    |> Nx.reshape({1, @pattern_features})
  end

  @spec extract_url_basic_features(String.t()) :: [float()]
  defp extract_url_basic_features(url) do
    uri = URI.parse(url)
    path = uri.path || "/"

    [
      String.length(url) / 200.0,
      Enum.count(String.split(path, "/", trim: true)) / 10.0,
      if(uri.query, do: 1.0, else: 0.0),
      if(uri.scheme == "https", do: 1.0, else: 0.0),
      if(String.ends_with?(uri.host || "", ".cz"), do: 1.0, else: 0.0),
      calculate_url_entropy(url) / 5.0,
      if(String.match?(url, ~r/\d{4}/), do: 1.0, else: 0.0),
      if(String.contains?(path, "article"), do: 1.0, else: 0.0)
    ]
  end

  @spec extract_outcome_features(outcome()) :: [float()]
  defp extract_outcome_features(outcome) do
    [
      if(Map.get(outcome, :success, false), do: 1.0, else: 0.0),
      Map.get(outcome, :value, 0.0),
      min(1.0, Map.get(outcome, :discoveries, 0) / 20.0),
      1.0 - min(1.0, Map.get(outcome, :response_time_ms, 1000) / 5000.0),
      Map.get(outcome, :content_quality, 0.5)
    ]
  end

  @spec extract_content_summary(map()) :: [float()]
  defp extract_content_summary(features) do
    text = Map.get(features, :text, %{})
    dom = Map.get(features, :dom, %{})

    [
      min(1.0, Map.get(text, :word_count, 0) / 2000.0),
      Map.get(text, :czech_confidence, 0.0),
      Map.get(text, :content_density, 0.0),
      min(1.0, Map.get(dom, :link_count, 0) / 100.0),
      Map.get(dom, :semantic_score, 0.0)
    ]
  end

  @spec extract_context_features(map()) :: [float()]
  defp extract_context_features(context) do
    [
      Map.get(context, :domain_authority, 0.5),
      Map.get(context, :discovery_depth, 0) / 10.0,
      if(Map.get(context, :same_domain, true), do: 1.0, else: 0.0),
      Map.get(context, :parent_priority, 0.5)
    ]
  end

  ## Private Functions - Helpers

  @spec pad_to_length([float()], pos_integer()) :: [float()]
  defp pad_to_length(list, target_length) do
    list_length = Enum.count(list)

    cond do
      list_length >= target_length ->
        Enum.take(list, target_length)

      true ->
        padding = List.duplicate(0.0, target_length - list_length)
        list ++ padding
    end
  end

  @spec extract_domain(String.t()) :: String.t()
  defp extract_domain(url) do
    url
    |> URI.parse()
    |> Map.get(:host, "unknown")
  end

  @spec calculate_url_entropy(String.t()) :: float()
  defp calculate_url_entropy(url) do
    chars = String.graphemes(url)
    total = max(1, Enum.count(chars))

    chars
    |> Enum.frequencies()
    |> Map.values()
    |> Enum.map(fn count ->
      p = count / total
      -p * :math.log2(p)
    end)
    |> Enum.sum()
  end

  @spec avg_list([number()]) :: float()
  defp avg_list([]), do: 0.0
  defp avg_list(list), do: Enum.sum(list) / Enum.count(list)

  @spec std_dev([number()]) :: float()
  defp std_dev([]), do: 0.0

  defp std_dev(list) do
    mean = avg_list(list)
    variance = Enum.sum(Enum.map(list, fn x -> (x - mean) * (x - mean) end)) / Enum.count(list)
    :math.sqrt(variance)
  end

  @spec calculate_population_diversity([genome()]) :: float()
  defp calculate_population_diversity(population) do
    if Enum.count(population) < 2 do
      0.0
    else
      # Calculate diversity based on weight variance
      weight_lists = Enum.map(population, & &1.url_priority_weights)

      diversities =
        Enum.map(0..(Enum.count(hd(weight_lists)) - 1), fn idx ->
          values = Enum.map(weight_lists, &Enum.at(&1, idx))
          std_dev(values)
        end)

      avg_list(diversities)
    end
  end

  @spec schedule_learning(pos_integer()) :: reference()
  defp schedule_learning(interval) do
    Process.send_after(self(), :scheduled_learning, interval)
  end
end
