defmodule PrismaticClaude.Mendel do
  @moduledoc """
  🧬 Mendel - Genetic Evolution Nucleus

  The organism's genetic memory and autonomous evolution engine. Mendel
  tracks every interaction, measures fitness, applies mutations, and
  selects stronger patterns to continuously evolve the organism's capabilities.

  ## Evolutionary Principles

  1. **Fitness Tracking**: Every response, decision, and outcome is measured
  2. **Genetic Memory**: Successful patterns are stored as evolutionary genes
  3. **Mutation**: Random variations introduce novelty and adaptation
  4. **Selection**: Better-performing patterns survive and reproduce
  5. **Generational Learning**: Each cycle builds upon previous knowledge

  ## Evolution Cycles

  Mendel operates in continuous 3-minute cycles:
  - **Observation**: Collect fitness data from recent organism activity
  - **Analysis**: Identify successful and unsuccessful patterns
  - **Mutation**: Apply random variations to prompts, strategies, parameters
  - **Selection**: Choose the best mutations for integration
  - **Archival**: Store successful genes for future generations

  ## Genetic Components

  - **Prompt Genes**: System prompts that guide agent behavior
  - **Strategy Genes**: Routing and processing strategies
  - **Parameter Genes**: Temperature, thresholds, timing values
  - **Behavior Genes**: Emergent patterns and response styles
  - **Interaction Genes**: User interface and communication patterns

  ## Autonomous Learning

  Unlike traditional ML, Mendel learns from real-world usage:
  - No training datasets - learns from actual user interactions
  - No explicit feedback - infers quality from response patterns
  - No retraining - evolution happens continuously during operation
  - No deployment cycles - improvements integrate automatically

  This creates a truly living system that grows smarter with every request.
  """

  use GenServer
  require Logger

  alias PrismaticClaude.Blackboard

  # Evolution configuration
  @cycle_interval_ms 180_000  # 3 minutes
  @mutation_rate 0.12  # 12% chance of mutation
  @selection_pressure 0.3  # Top 30% survive
  @genetic_diversity_target 0.7
  @fitness_history_window 100

  # Gene types and their mutation strategies
  @gene_types [
    :prompt_genes,
    :strategy_genes,
    :parameter_genes,
    :behavior_genes,
    :interaction_genes
  ]

  # ETS tables for genetic storage
  @gene_pool :mendel_gene_pool
  @fitness_history :mendel_fitness_history
  @evolution_log :mendel_evolution_log
  @active_experiments :mendel_experiments

  defstruct [
    :cycle_timer,
    :current_generation,
    :gene_pool,
    :fitness_tracker,
    :evolution_state,
    :mutation_engine,
    :selection_engine
  ]

  # ===== GenServer Lifecycle =====

  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> PrismaticClaude.Mendel.start_link(arg_1)
    result

    iex> PrismaticClaude.Mendel.start_link(arg_2)
    result

    iex> PrismaticClaude.Mendel.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  opts.

    iex> PrismaticClaude.Mendel.init([])
    result

    iex> PrismaticClaude.Mendel.init([])
    result

    iex> PrismaticClaude.Mendel.init([])
    result
  """
  def init(_opts) do
    # Initialize genetic storage
    gene_pool = :ets.new(@gene_pool, [:set, :public, :named_table, {:read_concurrency, true}])
    _fitness_history = :ets.new(@fitness_history, [:ordered_set, :public, :named_table])
    _evolution_log = :ets.new(@evolution_log, [:ordered_set, :public, :named_table])
    _experiments = :ets.new(@active_experiments, [:set, :public, :named_table])

    # Seed initial gene pool
    seed_initial_genes()

    # Start evolution cycle
    cycle_timer = Process.send_after(self(), :evolution_cycle, @cycle_interval_ms)

    state = %__MODULE__{
      cycle_timer: cycle_timer,
      current_generation: 0,
      gene_pool: gene_pool,
      fitness_tracker: %{},
      evolution_state: :observing,
      mutation_engine: init_mutation_engine(),
      selection_engine: init_selection_engine()
    }

    :telemetry.execute([:mendel, :started], %{}, %{})

    {:ok, state}
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

    iex> PrismaticClaude.Mendel.handle_info(:value, %{})
    result

    iex> PrismaticClaude.Mendel.handle_info(:value, %{})
    result

    iex> PrismaticClaude.Mendel.handle_info(:value, %{})
    result
  """
  def handle_info(:evolution_cycle, state) do
    # Main evolution cycle - the organism's genetic heartbeat
    new_generation = state.current_generation + 1

    :telemetry.execute([:mendel, :cycle, :start], %{generation: new_generation}, %{})

    Logger.info("Mendel evolution cycle #{new_generation} beginning")

    try do
      # Perform evolution cycle
      evolution_results = perform_evolution_cycle(new_generation)

      # Update state with evolution results
      updated_state = %{state |
        current_generation: new_generation,
        fitness_tracker: evolution_results.fitness_data,
        evolution_state: evolution_results.state
      }

      # Log evolution results
      log_evolution_cycle(new_generation, evolution_results)

      # Record in Blackboard for organism memory
      Blackboard.record_evolution_log(
        new_generation,
        evolution_results.mutations_applied,
        evolution_results.selections_made,
        evolution_results.fitness_scores
      )

      :telemetry.execute([:mendel, :cycle, :complete], %{
        generation: new_generation,
        mutations: length(evolution_results.mutations_applied),
        selections: length(evolution_results.selections_made)
      }, %{})

      Logger.info("Mendel evolution cycle #{new_generation} complete: #{length(evolution_results.mutations_applied)} mutations, #{length(evolution_results.selections_made)} selections")

      # Schedule next cycle
      cycle_timer = Process.send_after(self(), :evolution_cycle, @cycle_interval_ms)

      {:noreply, %{updated_state | cycle_timer: cycle_timer}}
    rescue
      e ->
        Logger.error("Evolution cycle #{new_generation} failed: #{inspect(e)}")

        :telemetry.execute([:mendel, :cycle, :error], %{generation: new_generation}, %{
          error: inspect(e)
        })

        # Continue with next cycle despite error
        cycle_timer = Process.send_after(self(), :evolution_cycle, @cycle_interval_ms)
        {:noreply, %{state | cycle_timer: cycle_timer}}
    end
  end

  @impl true
  @spec handle_call(tuple(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call from 1-element tuple and given  from and given state.

    iex> PrismaticClaude.Mendel.handle_call({1}, arg_1, %{})
    result

    iex> PrismaticClaude.Mendel.handle_call({2}, arg_2, %{})
    result

    iex> PrismaticClaude.Mendel.handle_call({3}, arg_3, %{})
    result
  """
  def handle_call({:get_genetic_status}, _from, state) do
    status = get_genetic_status(state)
    {:reply, status, state}
  end

  @impl true
  def handle_call({:get_fitness_data, gene_id}, _from, state) do
    fitness_data = get_gene_fitness_data(gene_id)
    {:reply, fitness_data, state}
  end

  @impl true
  def handle_call({:force_evolution_cycle}, _from, state) do
    # Force immediate evolution cycle (for testing/debugging)
    send(self(), :evolution_cycle)
    {:reply, :ok, state}
  end

  @impl true
  def handle_cast({:record_fitness, gene_id, fitness_score, metadata}, state) do
    record_gene_fitness(gene_id, fitness_score, metadata)
    {:noreply, state}
  end

  @impl true
  def handle_cast({:add_experimental_gene, gene_type, gene_data}, state) do
    do_add_experimental_gene(gene_type, gene_data)
    {:noreply, state}
  end

  # ===== Public API =====

  @doc """
  Records fitness score for a specific gene/pattern.
  Called by other parts of the organism when they observe results.
  """
  @spec record_fitness(term(), term(), term()) :: term()
  @doc """
  Executes record fitness.

    iex> PrismaticClaude.Mendel.record_fitness("id_1", arg_1, arg_1)
    result

    iex> PrismaticClaude.Mendel.record_fitness("id_2", arg_2, arg_2)
    result

    iex> PrismaticClaude.Mendel.record_fitness("id_3", arg_3, arg_3)
    result
  """
  def record_fitness(gene_id, fitness_score, metadata \\ %{}) do
    GenServer.cast(__MODULE__, {:record_fitness, gene_id, fitness_score, metadata})
  end

  @doc """
  Gets current genetic status and evolution metrics.
  """
  @spec get_genetic_status() :: {:ok, term()} | {:error, term()}
  def get_genetic_status do
    GenServer.call(__MODULE__, {:get_genetic_status}, 30_000)
  end

  @doc """
  Gets fitness data for a specific gene.
  """
  @spec get_fitness_data(term()) :: {:ok, term()} | {:error, term()}
  @doc """
  Gets fitness data given gene id.

    iex> PrismaticClaude.Mendel.get_fitness_data("id_1")
    {:ok, result}

    iex> PrismaticClaude.Mendel.get_fitness_data("id_2")
    {:ok, result}

    iex> PrismaticClaude.Mendel.get_fitness_data("id_3")
    {:ok, result}
  """
  def get_fitness_data(gene_id) do
    GenServer.call(__MODULE__, {:get_fitness_data, gene_id}, 30_000)
  end

  @doc """
  Adds an experimental gene for testing.
  """
  @spec add_experimental_gene(term(), term()) :: term()
  @doc """
  Adds experimental gene given gene type and given gene data.

    iex> PrismaticClaude.Mendel.add_experimental_gene(arg_1, arg_1)
    result

    iex> PrismaticClaude.Mendel.add_experimental_gene(arg_2, arg_2)
    result

    iex> PrismaticClaude.Mendel.add_experimental_gene(arg_3, arg_3)
    result
  """
  def add_experimental_gene(gene_type, gene_data) do
    GenServer.cast(__MODULE__, {:add_experimental_gene, gene_type, gene_data})
  end

  @doc """
  Forces an immediate evolution cycle (for testing).
  """
  @spec force_evolution_cycle() :: term()
  def force_evolution_cycle do
    GenServer.call(__MODULE__, {:force_evolution_cycle}, 30_000)
  end

  @doc """
  Gets the best gene of a specific type based on fitness.
  Used by other parts of the organism to get evolved behaviors.
  """
  @spec get_best_gene(term()) :: {:ok, term()} | {:error, term()}
  @doc """
  Gets best gene given gene type.

    iex> PrismaticClaude.Mendel.get_best_gene(arg_1)
    {:ok, result}

    iex> PrismaticClaude.Mendel.get_best_gene(arg_2)
    {:ok, result}

    iex> PrismaticClaude.Mendel.get_best_gene(arg_3)
    {:ok, result}
  """
  def get_best_gene(gene_type) do
    case :ets.lookup(@gene_pool, gene_type) do
      [{^gene_type, genes}] ->
        genes
        |> Enum.map(&enrich_gene_with_fitness/1)
        |> Enum.max_by(&(&1.fitness_score), fn -> nil end)

      [] ->
        nil
    end
  end

  @doc """
  Gets all genes of a specific type, sorted by fitness.
  """
  @spec get_genes_by_type(term()) :: {:ok, term()} | {:error, term()}
  @doc """
  Gets genes by type given gene type.

    iex> PrismaticClaude.Mendel.get_genes_by_type(arg_1)
    {:ok, result}

    iex> PrismaticClaude.Mendel.get_genes_by_type(arg_2)
    {:ok, result}

    iex> PrismaticClaude.Mendel.get_genes_by_type(arg_3)
    {:ok, result}
  """
  def get_genes_by_type(gene_type) do
    case :ets.lookup(@gene_pool, gene_type) do
      [{^gene_type, genes}] ->
        genes
        |> Enum.map(&enrich_gene_with_fitness/1)
        |> Enum.sort_by(&(&1.fitness_score), :desc)

      [] ->
        []
    end
  end

  @doc """
  Evolves a specific prompt based on feedback.
  Returns a potentially mutated version.
  """
  @spec evolve_prompt(term(), term()) :: term()
  @doc """
  Executes evolve prompt.

    iex> PrismaticClaude.Mendel.evolve_prompt(arg_1, arg_1)
    result

    iex> PrismaticClaude.Mendel.evolve_prompt(arg_2, arg_2)
    result

    iex> PrismaticClaude.Mendel.evolve_prompt(arg_3, arg_3)
    result
  """
  def evolve_prompt(original_prompt, feedback_score) do
    # Record fitness for this prompt
    prompt_hash = hash_content(original_prompt)
    record_fitness("prompt_#{prompt_hash}", feedback_score)

    # Potentially mutate based on fitness
    if feedback_score < 0.5 and :rand.uniform() < @mutation_rate do
      mutate_prompt(original_prompt)
    else
      original_prompt
    end
  end

  @doc """
  Suggests routing strategy based on evolved preferences.
  """
  @spec suggest_routing_strategy(term()) :: term()
  @doc """
  Executes suggest routing strategy.

    iex> PrismaticClaude.Mendel.suggest_routing_strategy(arg_1)
    result

    iex> PrismaticClaude.Mendel.suggest_routing_strategy(arg_2)
    result

    iex> PrismaticClaude.Mendel.suggest_routing_strategy(arg_3)
    result
  """
  def suggest_routing_strategy(task_context) do
    entropy = PrismaticClaude.TaskContext.entropy(task_context)

    # Find best strategy genes for this entropy level
    strategy_genes = get_genes_by_type(:strategy_genes)

    case find_best_strategy_for_entropy(strategy_genes, entropy) do
      nil ->
        # Fallback to default strategy
        default_strategy_for_entropy(entropy)

      strategy_gene ->
        strategy_gene.data.strategy
    end
  end

  @doc """
  Gets evolved parameters for a specific context.
  """
  @spec get_evolved_parameters(term()) :: {:ok, term()} | {:error, term()}
  @doc """
  Gets evolved parameters given context type.

    iex> PrismaticClaude.Mendel.get_evolved_parameters(arg_1)
    {:ok, result}

    iex> PrismaticClaude.Mendel.get_evolved_parameters(arg_2)
    {:ok, result}

    iex> PrismaticClaude.Mendel.get_evolved_parameters(arg_3)
    {:ok, result}
  """
  def get_evolved_parameters(context_type) do
    parameter_genes = get_genes_by_type(:parameter_genes)

    case Enum.find(parameter_genes, &(&1.data.context_type == context_type)) do
      nil ->
        # Return default parameters
        default_parameters()

      param_gene ->
        param_gene.data.parameters
    end
  end

  # ===== Private Functions =====

  defp seed_initial_genes do
    # Initialize gene pool with baseline genetic material
    initial_genes = %{
      prompt_genes: create_initial_prompt_genes(),
      strategy_genes: create_initial_strategy_genes(),
      parameter_genes: create_initial_parameter_genes(),
      behavior_genes: create_initial_behavior_genes(),
      interaction_genes: create_initial_interaction_genes()
    }

    Enum.each(initial_genes, fn {gene_type, genes} ->
      :ets.insert(@gene_pool, {gene_type, genes})
    end)

    Logger.info("Mendel genetic pool seeded with #{map_size(initial_genes)} gene types")
  end

  defp create_initial_prompt_genes do
    [
      create_gene("strategic_system", %{
        prompt: "You are a strategic analyst. Provide deep analysis and actionable insights.",
        traits: ["analytical", "systematic", "thorough"],
        fitness_score: 0.5
      }),
      create_gene("creative_system", %{
        prompt: "You are a creative writer. Generate imaginative and engaging content.",
        traits: ["creative", "imaginative", "engaging"],
        fitness_score: 0.5
      }),
      create_gene("technical_system", %{
        prompt: "You are a technical expert. Focus on accuracy and implementation details.",
        traits: ["technical", "precise", "detailed"],
        fitness_score: 0.5
      }),
      create_gene("empathetic_system", %{
        prompt: "You are an empathetic communicator. Focus on understanding and connection.",
        traits: ["empathetic", "understanding", "supportive"],
        fitness_score: 0.5
      })
    ]
  end

  defp create_initial_strategy_genes do
    [
      create_gene("direct_routing", %{
        strategy: :direct,
        entropy_range: {0.0, 0.4},
        description: "Single agent for simple tasks",
        fitness_score: 0.5
      }),
      create_gene("parallel_routing", %{
        strategy: :parallel,
        entropy_range: {0.4, 0.7},
        description: "Multiple agents for medium complexity",
        fitness_score: 0.5
      }),
      create_gene("ensemble_routing", %{
        strategy: :ensemble,
        entropy_range: {0.7, 1.0},
        description: "Consensus approach for high complexity",
        fitness_score: 0.5
      })
    ]
  end

  defp create_initial_parameter_genes do
    [
      create_gene("default_params", %{
        context_type: :default,
        parameters: %{
          temperature: 0.7,
          max_tokens: 1000,
          top_p: 0.9,
          timeout_ms: 30000
        },
        fitness_score: 0.5
      }),
      create_gene("creative_params", %{
        context_type: :creative,
        parameters: %{
          temperature: 0.9,
          max_tokens: 1500,
          top_p: 0.95,
          timeout_ms: 45000
        },
        fitness_score: 0.5
      }),
      create_gene("technical_params", %{
        context_type: :technical,
        parameters: %{
          temperature: 0.3,
          max_tokens: 2000,
          top_p: 0.8,
          timeout_ms: 60000
        },
        fitness_score: 0.5
      })
    ]
  end

  defp create_initial_behavior_genes do
    [
      create_gene("concise_style", %{
        behavior: :concise,
        description: "Brief, to-the-point responses",
        modifier: fn content -> String.slice(content, 0, 500) end,
        fitness_score: 0.5
      }),
      create_gene("detailed_style", %{
        behavior: :detailed,
        description: "Comprehensive, thorough responses",
        modifier: fn content -> content end,
        fitness_score: 0.5
      }),
      create_gene("conversational_style", %{
        behavior: :conversational,
        description: "Friendly, engaging communication",
        modifier: fn content -> content end,
        fitness_score: 0.5
      })
    ]
  end

  defp create_initial_interaction_genes do
    [
      create_gene("response_format", %{
        format: :standard,
        structure: %{
          greeting: false,
          summary: false,
          details: true,
          conclusion: false
        },
        fitness_score: 0.5
      }),
      create_gene("streaming_preference", %{
        preference: :adaptive,
        conditions: %{
          long_response: true,
          real_time: true,
          user_preference: :auto
        },
        fitness_score: 0.5
      })
    ]
  end

  defp create_gene(id, data) do
    %{
      id: id,
      data: data,
      generation: 0,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      parent_ids: [],
      mutation_history: [],
      fitness_history: []
    }
  end

  defp init_mutation_engine do
    %{
      prompt_mutators: [
        &mutate_prompt_tone/1,
        &mutate_prompt_style/1,
        &mutate_prompt_focus/1,
        &add_prompt_instruction/1
      ],
      strategy_mutators: [
        &mutate_strategy_threshold/1,
        &mutate_strategy_agent_count/1,
        &mutate_strategy_timeout/1
      ],
      parameter_mutators: [
        &mutate_temperature/1,
        &mutate_token_limit/1,
        &mutate_timeout/1
      ]
    }
  end

  defp init_selection_engine do
    %{
      selection_strategies: [
        :fitness_proportional,
        :tournament_selection,
        :elitist_selection
      ],
      current_strategy: :fitness_proportional
    }
  end

  defp perform_evolution_cycle(generation) do
    # Main evolution cycle implementation
    Logger.debug("Starting evolution cycle #{generation}")

    # 1. Collect fitness data from recent organism activity
    fitness_data = collect_fitness_data()

    # 2. Analyze current gene pool performance
    gene_analysis = analyze_gene_pool(fitness_data)

    # 3. Apply mutations to create genetic variation
    mutations_applied = apply_mutations(gene_analysis)

    # 4. Select best performing genes for survival
    selections_made = perform_selection(fitness_data)

    # 5. Update gene pool with evolved genes
    update_gene_pool(mutations_applied, selections_made)

    # 6. Archive successful patterns
    archive_successful_patterns(selections_made, fitness_data)

    %{
      generation: generation,
      fitness_data: fitness_data,
      gene_analysis: gene_analysis,
      mutations_applied: mutations_applied,
      selections_made: selections_made,
      fitness_scores: extract_fitness_scores(fitness_data),
      state: :completed
    }
  end

  defp collect_fitness_data do
    # Collect fitness data from Blackboard and recent activity
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    since = DateTime.add(now, -@cycle_interval_ms, :millisecond)

    # Get recent routing decisions and their outcomes
    routing_fitness = collect_routing_fitness(since)

    # Get recent agent performance
    agent_fitness = collect_agent_fitness(since)

    # Get recent response quality
    response_fitness = collect_response_fitness(since)

    # Combine all fitness data
    %{
      routing: routing_fitness,
      agents: agent_fitness,
      responses: response_fitness,
      collected_at: now,
      sample_size: length(routing_fitness) + length(agent_fitness) + length(response_fitness)
    }
  end

  defp collect_routing_fitness(since) do
    # Get routing decisions and infer fitness from outcomes
    Blackboard.get_memories(:routing_decision, :last_24h)
    |> Enum.filter(fn {_key, entry} ->
      entry_time = Map.get(entry, :decision_at) || Map.get(entry, :recorded_at)
      DateTime.compare(entry_time, since) == :gt
    end)
    |> Enum.map(fn {_key, entry} ->
      # Infer fitness from strategy success
      fitness_score = infer_routing_fitness(entry)

      %{
        gene_type: :strategy_genes,
        gene_id: "routing_#{Map.get(entry, :strategy)}",
        fitness_score: fitness_score,
        metadata: %{
          strategy: Map.get(entry, :strategy),
          entropy: Map.get(entry, :entropy),
          agents_used: length(Map.get(entry, :agents) || [])
        }
      }
    end)
  end

  defp collect_agent_fitness(since) do
    # Get agent traces and calculate performance fitness
    Blackboard.get_memories(:agent_trace, :last_24h)
    |> Enum.filter(fn {_key, entry} ->
      entry_time = Map.get(entry, :traced_at) || Map.get(entry, :recorded_at)
      DateTime.compare(entry_time, since) == :gt
    end)
    |> Enum.map(fn {_key, entry} ->
      # Calculate fitness from efficiency and success
      fitness_score = calculate_agent_fitness(entry)

      %{
        gene_type: :prompt_genes,
        gene_id: "agent_#{Map.get(entry, :agent_id)}",
        fitness_score: fitness_score,
        metadata: %{
          agent_id: Map.get(entry, :agent_id),
          duration_ms: Map.get(entry, :duration_ms),
          stage: Map.get(entry, :stage)
        }
      }
    end)
  end

  defp collect_response_fitness(since) do
    # Get response archives and use quality as fitness
    Blackboard.get_memories(:response_archive, :last_24h)
    |> Enum.filter(fn {_key, entry} ->
      entry_time = Map.get(entry, :archived_at) || Map.get(entry, :recorded_at)
      DateTime.compare(entry_time, since) == :gt
    end)
    |> Enum.map(fn {_key, entry} ->
      %{
        gene_type: :behavior_genes,
        gene_id: "response_#{Map.get(entry, :agent)}",
        fitness_score: Map.get(entry, :quality_score) || 0.5,
        metadata: %{
          agent: Map.get(entry, :agent),
          latency_ms: Map.get(entry, :latency_ms),
          content_length: Map.get(entry, :content_length)
        }
      }
    end)
  end

  defp infer_routing_fitness(routing_entry) do
    # Infer fitness from routing decision outcomes
    base_fitness = 0.5
    entropy = Map.get(routing_entry, :entropy, 0.0)
    strategy = Map.get(routing_entry, :strategy)

    # Adjust based on entropy handling
    entropy_bonus = if entropy > 0.7 and strategy in [:ensemble, :parallel] do
      0.2
    else
      0.0
    end

    # Adjust based on estimated vs actual duration (if available)
    duration_bonus = 0.1  # Placeholder - would compare estimated vs actual

    min(base_fitness + entropy_bonus + duration_bonus, 1.0)
  end

  defp calculate_agent_fitness(agent_entry) do
    # Calculate fitness from agent performance
    duration_ms = Map.get(agent_entry, :duration_ms) || 1000

    # Faster execution is better (up to a point)
    speed_score = case duration_ms do
      ms when ms <= 500 -> 1.0
      ms when ms <= 1000 -> 0.8
      ms when ms <= 2000 -> 0.6
      ms when ms <= 5000 -> 0.4
      _ -> 0.2
    end

    # Stage-specific bonuses
    stage_bonus = case Map.get(agent_entry, :stage) do
      :processing -> 0.1
      :analysis -> 0.15
      :generation -> 0.2
      _ -> 0.0
    end

    min(speed_score + stage_bonus, 1.0)
  end

  defp analyze_gene_pool(_fitness_data) do
    # Analyze current gene pool performance
    _gene_performance = %{}

    # Calculate average fitness for each gene type
    type_fitness =
      Enum.reduce(@gene_types, %{}, fn gene_type, acc ->
        genes = get_genes_by_type(gene_type)
        avg_fitness = calculate_average_fitness(genes)
        Map.put(acc, gene_type, avg_fitness)
      end)

    # Identify underperforming genes
    underperforming = find_underperforming_genes(type_fitness)

    # Calculate genetic diversity
    diversity_score = calculate_genetic_diversity()

    %{
      type_fitness: type_fitness,
      underperforming: underperforming,
      diversity_score: diversity_score,
      needs_mutation: diversity_score < @genetic_diversity_target,
      total_genes: count_total_genes()
    }
  end

  defp apply_mutations(gene_analysis) do
    mutations = []

    # Apply mutations to each gene type
    mutations = mutations ++ mutate_gene_type(:prompt_genes, gene_analysis)
    mutations = mutations ++ mutate_gene_type(:strategy_genes, gene_analysis)
    mutations = mutations ++ mutate_gene_type(:parameter_genes, gene_analysis)
    mutations = mutations ++ mutate_gene_type(:behavior_genes, gene_analysis)
    mutations = mutations ++ mutate_gene_type(:interaction_genes, gene_analysis)

    Logger.debug("Applied #{length(mutations)} mutations")
    mutations
  end

  defp mutate_gene_type(gene_type, gene_analysis) do
    genes = get_genes_by_type(gene_type)
    target_mutations = calculate_mutation_target(genes, gene_analysis)

    genes
    |> Enum.take_random(target_mutations)
    |> Enum.map(&mutate_gene(&1, gene_type))
    |> Enum.filter(&(&1 != nil))
  end

  defp calculate_mutation_target(genes, gene_analysis) do
    base_rate = length(genes) * @mutation_rate

    # Increase mutations if diversity is low
    diversity_multiplier = if gene_analysis.needs_mutation, do: 2.0, else: 1.0

    round(base_rate * diversity_multiplier)
  end

  defp mutate_gene(gene, gene_type) do
    case gene_type do
      :prompt_genes ->
        mutate_prompt_gene(gene)

      :strategy_genes ->
        mutate_strategy_gene(gene)

      :parameter_genes ->
        mutate_parameter_gene(gene)

      :behavior_genes ->
        mutate_behavior_gene(gene)

      :interaction_genes ->
        mutate_interaction_gene(gene)

      _ ->
        nil
    end
  end

  defp mutate_prompt_gene(gene) do
    mutators = [
      &mutate_prompt_tone/1,
      &mutate_prompt_style/1,
      &mutate_prompt_focus/1,
      &add_prompt_instruction/1
    ]

    mutator = Enum.random(mutators)
    mutated_prompt = mutator.(gene.data.prompt)

    %{gene |
      id: "#{gene.id}_mut_#{:rand.uniform(1000)}",
      data: %{gene.data | prompt: mutated_prompt},
      generation: gene.generation + 1,
      parent_ids: [gene.id],
      mutation_history: [%{
        mutator: function_name(mutator),
        applied_at: DateTime.utc_now() |> DateTime.truncate(:second)
      } | gene.mutation_history]
    }
  end

  defp mutate_strategy_gene(gene) do
    # Mutate strategy parameters
    mutated_data = case :rand.uniform(3) do
      1 -> mutate_strategy_threshold(gene.data)
      2 -> mutate_strategy_agent_count(gene.data)
      3 -> mutate_strategy_timeout(gene.data)
    end

    %{gene |
      id: "#{gene.id}_mut_#{:rand.uniform(1000)}",
      data: mutated_data,
      generation: gene.generation + 1,
      parent_ids: [gene.id]
    }
  end

  defp mutate_parameter_gene(gene) do
    # Mutate parameter values
    mutated_params = case :rand.uniform(3) do
      1 -> mutate_temperature(gene.data.parameters)
      2 -> mutate_token_limit(gene.data.parameters)
      3 -> mutate_timeout(gene.data.parameters)
    end

    %{gene |
      id: "#{gene.id}_mut_#{:rand.uniform(1000)}",
      data: %{gene.data | parameters: mutated_params},
      generation: gene.generation + 1,
      parent_ids: [gene.id]
    }
  end

  defp mutate_behavior_gene(gene) do
    # Simple behavior mutation - for now just copy
    %{gene |
      id: "#{gene.id}_mut_#{:rand.uniform(1000)}",
      generation: gene.generation + 1,
      parent_ids: [gene.id]
    }
  end

  defp mutate_interaction_gene(gene) do
    # Simple interaction mutation - for now just copy
    %{gene |
      id: "#{gene.id}_mut_#{:rand.uniform(1000)}",
      generation: gene.generation + 1,
      parent_ids: [gene.id]
    }
  end

  # Prompt mutation functions
  defp mutate_prompt_tone(prompt) do
    tones = ["helpful", "analytical", "creative", "precise", "friendly", "professional"]
    new_tone = Enum.random(tones)
    "You are a #{new_tone} " <> String.replace(prompt, ~r/^You are a \w+ /, "")
  end

  defp mutate_prompt_style(prompt) do
    styles = ["concise", "detailed", "step-by-step", "comprehensive"]
    style = Enum.random(styles)
    prompt <> " Be #{style} in your response."
  end

  defp mutate_prompt_focus(prompt) do
    focuses = ["accuracy", "creativity", "efficiency", "clarity", "depth"]
    focus = Enum.random(focuses)
    prompt <> " Focus on #{focus}."
  end

  defp add_prompt_instruction(prompt) do
    instructions = [
      "Think carefully before responding.",
      "Consider multiple perspectives.",
      "Provide examples when helpful.",
      "Be specific and actionable.",
      "Explain your reasoning."
    ]

    instruction = Enum.random(instructions)
    prompt <> " " <> instruction
  end

  # Strategy mutation functions
  defp mutate_strategy_threshold(data) do
    case data do
      %{entropy_range: {low, high}} ->
        # Slightly adjust thresholds
        new_low = max(0.0, low + (:rand.uniform() - 0.5) * 0.1)
        new_high = min(1.0, high + (:rand.uniform() - 0.5) * 0.1)
        %{data | entropy_range: {new_low, new_high}}

      _ ->
        data
    end
  end

  defp mutate_strategy_agent_count(data) do
    # Mutation not applicable to all strategy data
    data
  end

  defp mutate_strategy_timeout(data) do
    # Mutation not applicable to all strategy data
    data
  end

  # Parameter mutation functions
  defp mutate_temperature(params) do
    current_temp = params.temperature || 0.7
    # Adjust temperature by ±0.2
    new_temp = max(0.0, min(2.0, current_temp + (:rand.uniform() - 0.5) * 0.4))
    %{params | temperature: new_temp}
  end

  defp mutate_token_limit(params) do
    current_limit = params.max_tokens || 1000
    # Adjust by ±20%
    adjustment = round(current_limit * (:rand.uniform() - 0.5) * 0.4)
    new_limit = max(100, current_limit + adjustment)
    %{params | max_tokens: new_limit}
  end

  defp mutate_timeout(params) do
    current_timeout = params.timeout_ms || 30000
    # Adjust by ±30%
    adjustment = round(current_timeout * (:rand.uniform() - 0.5) * 0.6)
    new_timeout = max(5000, current_timeout + adjustment)
    %{params | timeout_ms: new_timeout}
  end

  defp perform_selection(fitness_data) do
    # Select best genes for survival based on fitness
    selections = []

    # Perform selection for each gene type
    selections = selections ++ select_genes(:prompt_genes, fitness_data)
    selections = selections ++ select_genes(:strategy_genes, fitness_data)
    selections = selections ++ select_genes(:parameter_genes, fitness_data)
    selections = selections ++ select_genes(:behavior_genes, fitness_data)
    selections = selections ++ select_genes(:interaction_genes, fitness_data)

    Logger.debug("Selected #{length(selections)} genes for survival")
    selections
  end

  defp select_genes(gene_type, _fitness_data) do
    genes = get_genes_by_type(gene_type)

    if genes != [] do
      # Sort by fitness
      sorted_genes = Enum.sort_by(genes, &(&1.fitness_score), :desc)

      # Select top performers
      survival_count = max(1, round(length(sorted_genes) * @selection_pressure))
      survivors = Enum.take(sorted_genes, survival_count)

      # Also include some random survivors for diversity
      diversity_count = max(1, round(length(sorted_genes) * 0.1))
      remaining = Enum.drop(sorted_genes, survival_count)
      diversity_survivors = Enum.take_random(remaining, min(diversity_count, length(remaining)))

      survivors ++ diversity_survivors
    else
      []
    end
  end

  defp update_gene_pool(mutations, selections) do
    # Update gene pool with new generations
    all_new_genes = mutations ++ selections

    # Group by gene type
    genes_by_type =
      all_new_genes
      |> Enum.group_by(&determine_gene_type/1)

    # Update ETS tables
    Enum.each(genes_by_type, fn {gene_type, genes} ->
      :ets.insert(@gene_pool, {gene_type, genes})
    end)

    Logger.debug("Updated gene pool with #{length(all_new_genes)} genes")
  end

  defp determine_gene_type(gene) do
    # Determine gene type from gene structure
    cond do
      Map.has_key?(gene.data, :prompt) -> :prompt_genes
      Map.has_key?(gene.data, :strategy) -> :strategy_genes
      Map.has_key?(gene.data, :parameters) -> :parameter_genes
      Map.has_key?(gene.data, :behavior) -> :behavior_genes
      Map.has_key?(gene.data, :format) -> :interaction_genes
      true -> :unknown_genes
    end
  end

  defp archive_successful_patterns(selections, _fitness_data) do
    # Archive particularly successful patterns for future reference
    high_performers = Enum.filter(selections, &(&1.fitness_score > 0.8))

    Enum.each(high_performers, fn gene ->
      archive_entry = %{
        gene_id: gene.id,
        gene_type: determine_gene_type(gene),
        fitness_score: gene.fitness_score,
        generation: gene.generation,
        data: gene.data,
        archived_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      :ets.insert(@evolution_log, {DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix(), archive_entry})
    end)

    Logger.debug("Archived #{length(high_performers)} high-performing genes")
  end

  defp extract_fitness_scores(fitness_data) do
    # Extract all fitness scores for statistics
    all_scores = []

    all_scores = all_scores ++ Enum.map(fitness_data.routing, &(&1.fitness_score))
    all_scores = all_scores ++ Enum.map(fitness_data.agents, &(&1.fitness_score))
    all_scores = all_scores ++ Enum.map(fitness_data.responses, &(&1.fitness_score))

    all_scores
  end

  defp log_evolution_cycle(generation, results) do
    log_entry = %{
      generation: generation,
      mutations_count: length(results.mutations_applied),
      selections_count: length(results.selections_made),
      avg_fitness: calculate_average_fitness_from_scores(results.fitness_scores),
      genetic_diversity: calculate_genetic_diversity(),
      logged_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    :ets.insert(@evolution_log, {generation, log_entry})
  end

  # Helper functions
  defp enrich_gene_with_fitness(gene) do
    fitness_data = get_gene_fitness_data(gene.id)
    %{gene | fitness_score: fitness_data.avg_fitness || gene.fitness_score || 0.5}
  end

  defp record_gene_fitness(gene_id, fitness_score, metadata) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()

    fitness_entry = %{
      gene_id: gene_id,
      fitness_score: fitness_score,
      metadata: metadata,
      recorded_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    :ets.insert(@fitness_history, {"#{gene_id}_#{timestamp}", fitness_entry})

    # Cleanup old fitness entries to prevent unlimited growth
    cleanup_old_fitness_entries(gene_id)
  end

  defp cleanup_old_fitness_entries(gene_id) do
    # Keep only last N entries per gene
    pattern = "#{gene_id}_*"

    matching_entries =
      :ets.match(@fitness_history, {pattern, :"$1"})
      |> List.flatten()
      |> Enum.sort_by(&(&1.recorded_at), {:desc, DateTime})

    if length(matching_entries) > @fitness_history_window do
      to_delete = Enum.drop(matching_entries, @fitness_history_window)

      Enum.each(to_delete, fn entry ->
        timestamp = DateTime.to_unix(entry.recorded_at)
        :ets.delete(@fitness_history, "#{gene_id}_#{timestamp}")
      end)
    end
  end

  defp get_gene_fitness_data(gene_id) do
    pattern = "#{gene_id}_*"

    fitness_entries =
      :ets.match(@fitness_history, {pattern, :"$1"})
      |> List.flatten()

    if fitness_entries != [] do
      scores = Enum.map(fitness_entries, &(&1.fitness_score))
      %{
        avg_fitness: Enum.sum(scores) / length(scores),
        min_fitness: Enum.min(scores),
        max_fitness: Enum.max(scores),
        sample_count: length(scores),
        recent_trend: calculate_trend(scores)
      }
    else
      %{
        avg_fitness: 0.5,
        min_fitness: 0.5,
        max_fitness: 0.5,
        sample_count: 0,
        recent_trend: 0.0
      }
    end
  end

  defp calculate_average_fitness(genes) do
    if genes != [] do
      fitness_scores = Enum.map(genes, &(&1.fitness_score || 0.5))
      Enum.sum(fitness_scores) / length(fitness_scores)
    else
      0.5
    end
  end

  defp calculate_average_fitness_from_scores([]), do: 0.5
  defp calculate_average_fitness_from_scores(scores) do
    Enum.sum(scores) / length(scores)
  end

  defp find_underperforming_genes(type_fitness) do
    threshold = 0.4

    type_fitness
    |> Enum.filter(fn {_type, fitness} -> fitness < threshold end)
    |> Enum.map(fn {type, _fitness} -> type end)
  end

  defp calculate_genetic_diversity do
    # Calculate diversity across all gene types
    all_genes = Enum.flat_map(@gene_types, &get_genes_by_type/1)
    unique_patterns = all_genes |> Enum.map(&hash_gene/1) |> Enum.uniq() |> length()
    total_genes = length(all_genes)

    if total_genes > 0, do: unique_patterns / total_genes, else: 0.0
  end

  defp count_total_genes do
    Enum.reduce(@gene_types, 0, fn gene_type, acc ->
      acc + length(get_genes_by_type(gene_type))
    end)
  end

  defp hash_gene(gene) do
    :crypto.hash(:sha256, inspect(gene.data)) |> Base.encode16()
  end

  defp hash_content(content) do
    :crypto.hash(:sha256, inspect(content)) |> Base.encode16(case: :lower)
  end

  defp function_name(fun) when is_function(fun) do
    info = Function.info(fun)
    "#{Keyword.get(info, :module)}.#{Keyword.get(info, :name)}/#{Keyword.get(info, :arity)}"
  end

  defp calculate_trend([]), do: 0.0
  defp calculate_trend([_single]), do: 0.0
  defp calculate_trend(values) do
    n = length(values)
    indices = Enum.to_list(1..n)

    x_avg = Enum.sum(indices) / n
    y_avg = Enum.sum(values) / n

    numerator =
      Enum.zip(indices, values)
      |> Enum.map(fn {x, y} -> (x - x_avg) * (y - y_avg) end)
      |> Enum.sum()

    denominator =
      indices
      |> Enum.map(&:math.pow(&1 - x_avg, 2))
      |> Enum.sum()

    if denominator == 0, do: 0.0, else: numerator / denominator
  end

  defp find_best_strategy_for_entropy(strategy_genes, entropy) do
    strategy_genes
    |> Enum.filter(fn gene ->
      case gene.data do
        %{entropy_range: {low, high}} ->
          entropy >= low and entropy <= high

        _ ->
          false
      end
    end)
    |> Enum.max_by(&(&1.fitness_score), fn -> nil end)
  end

  defp default_strategy_for_entropy(entropy) do
    cond do
      entropy <= 0.4 -> :direct
      entropy <= 0.7 -> :parallel
      true -> :ensemble
    end
  end

  defp default_parameters do
    %{
      temperature: 0.7,
      max_tokens: 1000,
      top_p: 0.9,
      timeout_ms: 30000
    }
  end

  defp do_add_experimental_gene(gene_type, gene_data) do
    experimental_gene = create_gene("experiment_#{:rand.uniform(10000)}", gene_data)
    :ets.insert(@active_experiments, {gene_type, experimental_gene})
  end

  defp get_genetic_status(state) do
    %{
      current_generation: state.current_generation,
      gene_pool_size: count_total_genes(),
      genetic_diversity: calculate_genetic_diversity(),
      evolution_state: state.evolution_state,
      cycle_interval_ms: @cycle_interval_ms,
      mutation_rate: @mutation_rate,
      selection_pressure: @selection_pressure,
      gene_type_distribution: get_gene_type_distribution(),
      fitness_summary: get_fitness_summary(),
      recent_evolution_log: get_recent_evolution_log()
    }
  end

  defp get_gene_type_distribution do
    Enum.reduce(@gene_types, %{}, fn gene_type, acc ->
      count = length(get_genes_by_type(gene_type))
      Map.put(acc, gene_type, count)
    end)
  end

  defp get_fitness_summary do
    all_genes = Enum.flat_map(@gene_types, &get_genes_by_type/1)
    fitness_scores = Enum.map(all_genes, &(&1.fitness_score || 0.5))

    if fitness_scores != [] do
      %{
        avg_fitness: Enum.sum(fitness_scores) / length(fitness_scores),
        min_fitness: Enum.min(fitness_scores),
        max_fitness: Enum.max(fitness_scores),
        total_genes: length(fitness_scores)
      }
    else
      %{
        avg_fitness: 0.5,
        min_fitness: 0.5,
        max_fitness: 0.5,
        total_genes: 0
      }
    end
  end

  defp get_recent_evolution_log do
    :ets.tab2list(@evolution_log)
    |> Enum.sort_by(fn {generation, _log} -> generation end, :desc)
    |> Enum.take(5)
    |> Enum.map(fn {_generation, log} -> log end)
  end

  # Additional helper for mutation
  defp mutate_prompt(prompt) do
    mutators = [
      &mutate_prompt_tone/1,
      &mutate_prompt_style/1,
      &mutate_prompt_focus/1
    ]

    mutator = Enum.random(mutators)
    mutator.(prompt)
  end
end
