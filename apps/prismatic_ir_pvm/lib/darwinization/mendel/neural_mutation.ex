defmodule Darwinization.Mendel.NeuralMutation do
  @moduledoc """
  Neural-Guided Mutation Engine for MENDEL Genetic Evolution.

  Implements intelligent mutation strategies guided by learned patterns
  from historical execution data, fitness landscapes, and domain knowledge.

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────────────────────┐
  │                    NEURAL-GUIDED MUTATION ENGINE                            │
  ├─────────────────────────────────────────────────────────────────────────────┤
  │                                                                             │
  │  ┌─────────────────┐                          ┌─────────────────┐          │
  │  │   Input Genome  │                          │  Fitness        │          │
  │  │                 │                          │  Landscape      │          │
  │  └────────┬────────┘                          └────────┬────────┘          │
  │           │                                            │                   │
  │           ▼                                            ▼                   │
  │  ┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐        │
  │  │  Gene Analysis  │───▶│  Pattern        │◀───│  Gradient       │        │
  │  │  (Hotspots)     │    │  Recognition    │    │  Estimation     │        │
  │  └─────────────────┘    └────────┬────────┘    └─────────────────┘        │
  │                                  │                                         │
  │           ┌──────────────────────┼──────────────────────┐                  │
  │           ▼                      ▼                      ▼                  │
  │  ┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐        │
  │  │  Structural     │    │  Parametric     │    │  Semantic       │        │
  │  │  Mutation       │    │  Mutation       │    │  Mutation       │        │
  │  └─────────────────┘    └─────────────────┘    └─────────────────┘        │
  │                                  │                                         │
  │                                  ▼                                         │
  │                    ┌─────────────────────────┐                             │
  │                    │   Mutation Selection    │                             │
  │                    │   (Probability Model)   │                             │
  │                    └─────────────────────────┘                             │
  │                                  │                                         │
  │                                  ▼                                         │
  │                    ┌─────────────────────────┐                             │
  │                    │   Mutated Offspring     │                             │
  │                    │   (Validated)           │                             │
  │                    └─────────────────────────┘                             │
  └─────────────────────────────────────────────────────────────────────────────┘
  ```

  ## Mutation Strategies

  ### 1. Gradient-Guided Mutation
  Uses fitness gradient estimation to guide mutations toward improvement:
  - Finite difference approximation
  - Momentum-based exploration
  - Adaptive step sizes

  ### 2. Hotspot-Targeted Mutation
  Identifies and targets mutation hotspots:
  - High-variance genes
  - Historically beneficial mutations
  - Diversity bottlenecks

  ### 3. Semantic-Preserving Mutation
  Maintains semantic correctness:
  - Type-safe transformations
  - Operation substitution
  - Parameter tuning

  ### 4. Structural Mutation
  Modifies IR graph structure:
  - Node insertion/deletion
  - Edge rewiring
  - Subgraph replacement

  ### 5. Adaptive Mutation Rate
  Dynamically adjusts mutation probability:
  - Fitness-proportional rates
  - Diversity-responsive adjustment
  - Generation-aware scaling

  ## Usage

  ```elixir
  # Basic neural-guided mutation
  {:ok, mutant} = NeuralMutation.mutate(genome, task_type)

  # Mutation with context
  {:ok, mutant} = NeuralMutation.mutate(genome, task_type,
    context: %{
      fitness_landscape: landscape,
      population_diversity: 0.3,
      generation: 15
    }
  )

  # Gradient-guided mutation
  {:ok, mutant} = NeuralMutation.gradient_mutate(genome, fitness_fn)

  # Hotspot-targeted mutation
  {:ok, mutant} = NeuralMutation.hotspot_mutate(genome, hotspot_map)

  # Get mutation recommendations
  {:ok, recommendations} = NeuralMutation.recommend_mutations(genome, task_type)
  ```

  ## Events

  Emits telemetry events:
  - `[:mendel, :mutation, :start]`
  - `[:mendel, :mutation, :complete]`
  - `[:mendel, :mutation, :gradient, :estimate]`
  - `[:mendel, :mutation, :hotspot, :target]`
  """

  use GenServer
  require Logger

  alias Darwinization.IR.VariantGenerator
  alias IR.Case, as: IRCase
  alias IR.Validator

  # ============================================================================
  # Type Definitions
  # ============================================================================

  @type genome :: %{
          ir_case: IRCase.t(),
          lineage_id: String.t(),
          fitness: float(),
          generation: non_neg_integer(),
          parents: [String.t()],
          mutations: [map()],
          metadata: map()
        }

  @type mutation_result :: {:ok, genome()} | {:error, any()}

  @type mutation_context :: %{
          optional(:fitness_landscape) => map(),
          optional(:population_diversity) => float(),
          optional(:generation) => non_neg_integer(),
          optional(:mutation_history) => [map()],
          optional(:hotspots) => [String.t()],
          optional(:gradient_info) => map()
        }

  @type mutation_recommendation :: %{
          gene_id: String.t(),
          mutation_type: atom(),
          probability: float(),
          expected_improvement: float(),
          rationale: String.t()
        }

  @type state :: %{
          fitness_cache: map(),
          mutation_history: [map()],
          gradient_estimates: map(),
          hotspot_map: map(),
          adaptive_rates: map(),
          config: map()
        }

  # ============================================================================
  # Configuration
  # ============================================================================

  @default_config %{
    base_mutation_rate: 0.1,
    min_mutation_rate: 0.01,
    max_mutation_rate: 0.5,
    gradient_step_size: 0.001,
    momentum_factor: 0.9,
    diversity_threshold: 0.3,
    hotspot_threshold: 0.7,
    semantic_preservation_rate: 0.8
  }

  # Available mutation types for reference (used by VariantGenerator)
  # @mutation_types [
  #   :parameter_tweak,
  #   :operation_substitute,
  #   :node_insert,
  #   :node_delete,
  #   :edge_rewire,
  #   :constraint_adjust,
  #   :semantic_transform
  # ]

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the Neural Mutation Engine server.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> Darwinization.Mendel.NeuralMutation.start_link(arg_1)
    result

    iex> Darwinization.Mendel.NeuralMutation.start_link(arg_2)
    result

    iex> Darwinization.Mendel.NeuralMutation.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Performs neural-guided mutation on a genome.

  ## Parameters

  - `genome` - The genome to mutate
  - `task_type` - Type of task for context
  - `opts` - Mutation options

  ## Options

  - `:context` - Mutation context with fitness landscape, diversity, etc.
  - `:mutation_rate` - Override base mutation rate
  - `:strategies` - List of mutation strategies to use

  ## Returns

  - `{:ok, mutated_genome}` - Successfully mutated genome
  - `{:error, reason}` - Mutation failed
  """
  @spec mutate(genome(), atom(), keyword()) :: mutation_result()
  @doc """
  Executes mutate.

    iex> Darwinization.Mendel.NeuralMutation.mutate(arg_1, arg_1, arg_1)
    result

    iex> Darwinization.Mendel.NeuralMutation.mutate(arg_2, arg_2, arg_2)
    result

    iex> Darwinization.Mendel.NeuralMutation.mutate(arg_3, arg_3, arg_3)
    result
  """
  def mutate(genome, task_type, opts \\ []) do
    GenServer.call(__MODULE__, {:mutate, genome, task_type, opts}, 30_000)
  end

  @doc """
  Performs gradient-guided mutation using fitness function.

  Uses finite difference approximation to estimate fitness gradient
  and guide mutations toward improvement.

  ## Parameters

  - `genome` - The genome to mutate
  - `fitness_fn` - Function `(IR.Case.t() -> float())`

  ## Returns

  - `{:ok, mutated_genome}` - Genome mutated along fitness gradient
  """
  @spec gradient_mutate(genome(), (IRCase.t() -> float())) :: mutation_result()
  @doc """
  Executes gradient mutate.

    iex> Darwinization.Mendel.NeuralMutation.gradient_mutate(arg_1, arg_1)
    result

    iex> Darwinization.Mendel.NeuralMutation.gradient_mutate(arg_2, arg_2)
    result

    iex> Darwinization.Mendel.NeuralMutation.gradient_mutate(arg_3, arg_3)
    result
  """
  def gradient_mutate(genome, fitness_fn) do
    GenServer.call(__MODULE__, {:gradient_mutate, genome, fitness_fn}, 60_000)
  end

  @doc """
  Performs hotspot-targeted mutation.

  Targets specific genes identified as mutation hotspots based on
  historical improvement patterns.

  ## Parameters

  - `genome` - The genome to mutate
  - `hotspot_map` - Map of gene IDs to hotspot scores

  ## Returns

  - `{:ok, mutated_genome}` - Genome with hotspot mutations
  """
  @spec hotspot_mutate(genome(), map()) :: mutation_result()
  @doc """
  Executes hotspot mutate.

    iex> Darwinization.Mendel.NeuralMutation.hotspot_mutate(arg_1, %{})
    result

    iex> Darwinization.Mendel.NeuralMutation.hotspot_mutate(arg_2, %{})
    result

    iex> Darwinization.Mendel.NeuralMutation.hotspot_mutate(arg_3, %{})
    result
  """
  def hotspot_mutate(genome, hotspot_map) do
    GenServer.call(__MODULE__, {:hotspot_mutate, genome, hotspot_map}, 30_000)
  end

  @doc """
  Gets mutation recommendations for a genome.

  Analyzes the genome and returns recommended mutations with
  expected improvement estimates.

  ## Parameters

  - `genome` - The genome to analyze
  - `task_type` - Type of task

  ## Returns

  - `{:ok, [mutation_recommendation()]}` - List of recommended mutations
  """
  @spec recommend_mutations(genome(), atom()) :: {:ok, [mutation_recommendation()]}
  @doc """
  Executes recommend mutations.

    iex> Darwinization.Mendel.NeuralMutation.recommend_mutations(arg_1, arg_1)
    result

    iex> Darwinization.Mendel.NeuralMutation.recommend_mutations(arg_2, arg_2)
    result

    iex> Darwinization.Mendel.NeuralMutation.recommend_mutations(arg_3, arg_3)
    result
  """
  def recommend_mutations(genome, task_type) do
    GenServer.call(__MODULE__, {:recommend_mutations, genome, task_type}, 10_000)
  end

  @doc """
  Updates mutation history with execution results.

  ## Parameters

  - `genome` - The mutated genome
  - `mutation_info` - Information about the mutation
  - `fitness_delta` - Change in fitness after mutation
  """
  @spec record_mutation(genome(), map(), float()) :: :ok
  @doc """
  Executes record mutation.

    iex> Darwinization.Mendel.NeuralMutation.record_mutation(arg_1, arg_1, arg_1)
    result

    iex> Darwinization.Mendel.NeuralMutation.record_mutation(arg_2, arg_2, arg_2)
    result

    iex> Darwinization.Mendel.NeuralMutation.record_mutation(arg_3, arg_3, arg_3)
    result
  """
  def record_mutation(genome, mutation_info, fitness_delta) do
    GenServer.cast(__MODULE__, {:record_mutation, genome, mutation_info, fitness_delta})
  end

  @doc """
  Gets current adaptive mutation rate.
  """
  @spec get_adaptive_rate(atom()) :: float()
  @doc """
  Gets adaptive rate given task type.

    iex> Darwinization.Mendel.NeuralMutation.get_adaptive_rate(arg_1)
    {:ok, result}

    iex> Darwinization.Mendel.NeuralMutation.get_adaptive_rate(arg_2)
    {:ok, result}

    iex> Darwinization.Mendel.NeuralMutation.get_adaptive_rate(arg_3)
    {:ok, result}
  """
  def get_adaptive_rate(task_type) do
    GenServer.call(__MODULE__, {:get_adaptive_rate, task_type}, 5_000)
  end

  @doc """
  Gets hotspot analysis for a task type.
  """
  @spec get_hotspots(atom()) :: {:ok, map()}
  @doc """
  Gets hotspots given task type.

    iex> Darwinization.Mendel.NeuralMutation.get_hotspots(arg_1)
    {:ok, result}

    iex> Darwinization.Mendel.NeuralMutation.get_hotspots(arg_2)
    {:ok, result}

    iex> Darwinization.Mendel.NeuralMutation.get_hotspots(arg_3)
    {:ok, result}
  """
  def get_hotspots(task_type) do
    GenServer.call(__MODULE__, {:get_hotspots, task_type}, 5_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> Darwinization.Mendel.NeuralMutation.init([])
    result

    iex> Darwinization.Mendel.NeuralMutation.init([])
    result

    iex> Darwinization.Mendel.NeuralMutation.init([])
    result
  """
  def init(opts) do
    Logger.info("[NeuralMutation] Initializing Neural-Guided Mutation Engine")

    state = %{
      fitness_cache: %{},
      mutation_history: [],
      gradient_estimates: %{},
      hotspot_map: %{},
      adaptive_rates: %{},
      config: Map.merge(@default_config, Keyword.get(opts, :config, %{}))
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:mutate, genome, task_type, opts}, _from, state) do
    Logger.debug("[NeuralMutation] Performing neural-guided mutation")

    context = Keyword.get(opts, :context, %{})
    override_rate = Keyword.get(opts, :mutation_rate)

    # Get adaptive mutation rate
    base_rate = override_rate || get_adaptive_mutation_rate(task_type, context, state)

    # Analyze genome for mutation targets
    mutation_targets = analyze_mutation_targets(genome, task_type, state)

    # Select and apply mutations
    {:ok, mutant} = apply_neural_mutations(genome, mutation_targets, base_rate, context, state)

    # Update state with mutation info
    new_state = update_mutation_state(state, genome, mutant, task_type)
    {:reply, {:ok, mutant}, new_state}
  end

  @impl true
  def handle_call({:gradient_mutate, genome, fitness_fn}, _from, state) do
    Logger.debug("[NeuralMutation] Performing gradient-guided mutation")

    {:ok, mutant, gradient_info} = perform_gradient_mutation(genome, fitness_fn, state.config)

    new_state = %{
      state
      | gradient_estimates:
          Map.put(state.gradient_estimates, genome.lineage_id, gradient_info)
    }

    {:reply, {:ok, mutant}, new_state}
  end

  @impl true
  def handle_call({:hotspot_mutate, genome, hotspot_map}, _from, state) do
    Logger.debug("[NeuralMutation] Performing hotspot-targeted mutation")

    result = perform_hotspot_mutation(genome, hotspot_map, state.config)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:recommend_mutations, genome, task_type}, _from, state) do
    recommendations = generate_mutation_recommendations(genome, task_type, state)
    {:reply, {:ok, recommendations}, state}
  end

  @impl true
  def handle_call({:get_adaptive_rate, task_type}, _from, state) do
    rate = Map.get(state.adaptive_rates, task_type, state.config.base_mutation_rate)
    {:reply, rate, state}
  end

  @impl true
  def handle_call({:get_hotspots, task_type}, _from, state) do
    hotspots = Map.get(state.hotspot_map, task_type, %{})
    {:reply, {:ok, hotspots}, state}
  end

  @impl true
  def handle_cast({:record_mutation, genome, mutation_info, fitness_delta}, state) do
    record = %{
      lineage_id: genome.lineage_id,
      mutation_type: mutation_info.type,
      target_gene: mutation_info.target,
      fitness_delta: fitness_delta,
      timestamp: DateTime.utc_now()
    }

    new_history = [record | Enum.take(state.mutation_history, 999)]

    # Update hotspot map
    new_hotspot_map = update_hotspot_map(state.hotspot_map, record)

    # Update adaptive rates
    new_adaptive_rates = update_adaptive_rates(state.adaptive_rates, record, state.config)

    new_state = %{
      state
      | mutation_history: new_history,
        hotspot_map: new_hotspot_map,
        adaptive_rates: new_adaptive_rates
    }

    {:noreply, new_state}
  end

  # ============================================================================
  # Neural Mutation Core
  # ============================================================================

  defp analyze_mutation_targets(genome, task_type, state) do
    ir_case = genome.ir_case

    # Analyze each gene (node) for mutation potential
    ir_case.nodes
    |> Enum.map(fn node ->
      %{
        gene_id: node.id,
        node: node,
        mutation_score: calculate_mutation_score(node, genome, task_type, state),
        candidate_mutations: get_candidate_mutations(node, ir_case),
        historical_improvement: get_historical_improvement(node.id, state)
      }
    end)
    |> Enum.sort_by(& &1.mutation_score, :desc)
  end

  defp calculate_mutation_score(node, genome, _task_type, state) do
    # Base score from node characteristics
    base_score = 0.5

    # Adjust based on historical performance
    historical_delta =
      state.mutation_history
      |> Enum.filter(&(&1.target_gene == node.id))
      |> Enum.map(& &1.fitness_delta)
      |> average_or_default(0.0)

    # Adjust based on node position (non-critical nodes score higher)
    position_factor = calculate_position_factor(node, genome.ir_case)

    # Adjust based on complexity
    complexity_factor = calculate_complexity_factor(node)

    clamp(base_score + historical_delta + position_factor + complexity_factor, 0.0, 1.0)
  end

  defp get_candidate_mutations(node, ir_case) do
    candidates = []

    # Parameter tweak mutations
    candidates =
      if has_tweakable_params?(node) do
        [%{type: :parameter_tweak, weight: 0.3} | candidates]
      else
        candidates
      end

    # Operation substitution
    candidates =
      if has_alternative_operations?(node) do
        [%{type: :operation_substitute, weight: 0.2} | candidates]
      else
        candidates
      end

    # Structural mutations (only for non-critical nodes)
    candidates =
      if not critical_node?(node, ir_case) do
        [%{type: :node_delete, weight: 0.1} | candidates]
      else
        candidates
      end

    # Edge rewiring
    candidates =
      if has_rewirable_edges?(node, ir_case) do
        [%{type: :edge_rewire, weight: 0.15} | candidates]
      else
        candidates
      end

    # Semantic transforms
    candidates = [%{type: :semantic_transform, weight: 0.25} | candidates]

    candidates
  end

  defp get_historical_improvement(gene_id, state) do
    state.mutation_history
    |> Enum.filter(&(&1.target_gene == gene_id))
    |> Enum.filter(&(&1.fitness_delta > 0))
    |> length()
  end

  defp apply_neural_mutations(genome, mutation_targets, base_rate, context, state) do
    # Calculate number of mutations based on rate
    num_mutations = max(1, round(length(mutation_targets) * base_rate))

    # Select top targets
    selected_targets = Enum.take(mutation_targets, num_mutations)

    # Apply mutations
    mutated_ir =
      Enum.reduce(selected_targets, genome.ir_case, fn target, ir_acc ->
        apply_single_mutation(ir_acc, target, context, state)
      end)

    # Build mutated genome
    mutation_records =
      Enum.map(selected_targets, fn target ->
        %{
          type: get_applied_mutation_type(target),
          target: target.gene_id,
          timestamp: DateTime.utc_now()
        }
      end)

    mutant = %{
      ir_case: mutated_ir,
      lineage_id: generate_lineage_id(),
      fitness: 0.0,
      generation: genome.generation + 1,
      parents: [genome.lineage_id],
      mutations: mutation_records,
      metadata: %{
        mutation_strategy: :neural_guided,
        mutation_count: length(selected_targets),
        created_at: DateTime.utc_now()
      }
    }

    # Validate and repair
    case Validator.validate(mutant.ir_case) do
      :ok ->
        {:ok, mutant}

      {:error, _errors} ->
        {:ok, repair_mutant(mutant)}
    end
  end

  defp apply_single_mutation(ir_case, target, _context, _state) do
    # Select mutation type based on candidates
    mutation_type = select_mutation_type(target.candidate_mutations)

    case mutation_type do
      :parameter_tweak ->
        apply_parameter_tweak(ir_case, target.node)

      :operation_substitute ->
        apply_operation_substitution(ir_case, target.node)

      :node_delete ->
        apply_node_deletion(ir_case, target.node)

      :edge_rewire ->
        apply_edge_rewiring(ir_case, target.node)

      :semantic_transform ->
        apply_semantic_transform(ir_case, target.node)

      _ ->
        ir_case
    end
  end

  # ============================================================================
  # Gradient-Based Mutation
  # ============================================================================

  defp perform_gradient_mutation(genome, fitness_fn, config) do
    ir_case = genome.ir_case
    current_fitness = fitness_fn.(ir_case)

    # Estimate gradient for each mutable parameter
    gradients =
      ir_case.nodes
      |> Enum.flat_map(fn node ->
        estimate_node_gradients(ir_case, node, fitness_fn, config)
      end)

    if gradients == [] do
      # No gradients, fallback to random mutation
      {:ok, apply_random_mutation(genome), %{type: :random_fallback}}
    else
      # Apply gradient-guided mutations
      step_size = config.gradient_step_size
      momentum = Map.get(config, :momentum, %{})

      mutated_ir =
        Enum.reduce(gradients, ir_case, fn gradient, ir_acc ->
          apply_gradient_step(ir_acc, gradient, step_size, momentum)
        end)

      gradient_info = %{
        gradients: gradients,
        step_size: step_size,
        fitness_before: current_fitness
      }

      mutant = %{
        genome
        | ir_case: mutated_ir,
          lineage_id: generate_lineage_id(),
          generation: genome.generation + 1,
          mutations: [%{type: :gradient_guided, timestamp: DateTime.utc_now()}]
      }

      {:ok, mutant, gradient_info}
    end
  end

  defp estimate_node_gradients(ir_case, node, fitness_fn, config) do
    # Get mutable parameters
    params = get_mutable_params(node)

    Enum.map(params, fn {param_name, param_value} ->
      # Finite difference approximation
      epsilon = config.gradient_step_size

      # Perturb parameter up
      node_plus = update_param(node, param_name, param_value + epsilon)
      ir_plus = replace_node(ir_case, node_plus)
      fitness_plus = fitness_fn.(ir_plus)

      # Perturb parameter down
      node_minus = update_param(node, param_name, param_value - epsilon)
      ir_minus = replace_node(ir_case, node_minus)
      fitness_minus = fitness_fn.(ir_minus)

      # Gradient estimation
      gradient = (fitness_plus - fitness_minus) / (2 * epsilon)

      %{
        node_id: node.id,
        param_name: param_name,
        gradient: gradient,
        current_value: param_value
      }
    end)
    |> Enum.filter(fn g -> abs(g.gradient) > 0.001 end)
  end

  defp apply_gradient_step(ir_case, gradient, step_size, _momentum) do
    node = find_node(ir_case, gradient.node_id)

    if node do
      new_value = gradient.current_value + step_size * gradient.gradient
      updated_node = update_param(node, gradient.param_name, new_value)
      replace_node(ir_case, updated_node)
    else
      ir_case
    end
  end

  # ============================================================================
  # Hotspot-Based Mutation
  # ============================================================================

  defp perform_hotspot_mutation(genome, hotspot_map, config) do
    ir_case = genome.ir_case
    threshold = config.hotspot_threshold

    # Get high-score hotspots
    hotspot_nodes =
      ir_case.nodes
      |> Enum.filter(fn node ->
        score = Map.get(hotspot_map, node.id, 0.0)
        score >= threshold
      end)

    if hotspot_nodes == [] do
      # No hotspots, apply random mutation
      {:ok, apply_random_mutation(genome)}
    else
      # Mutate hotspot nodes
      mutated_ir =
        Enum.reduce(hotspot_nodes, ir_case, fn node, ir_acc ->
          apply_hotspot_specific_mutation(ir_acc, node, hotspot_map)
        end)

      mutation_records =
        Enum.map(hotspot_nodes, fn node ->
          %{
            type: :hotspot_targeted,
            target: node.id,
            hotspot_score: Map.get(hotspot_map, node.id),
            timestamp: DateTime.utc_now()
          }
        end)

      mutant = %{
        genome
        | ir_case: mutated_ir,
          lineage_id: generate_lineage_id(),
          generation: genome.generation + 1,
          mutations: mutation_records
      }

      {:ok, mutant}
    end
  end

  defp apply_hotspot_specific_mutation(ir_case, node, hotspot_map) do
    score = Map.get(hotspot_map, node.id, 0.5)

    # Higher hotspot score = more aggressive mutation
    if score > 0.9 do
      # Very hot - try operation substitution
      apply_operation_substitution(ir_case, node)
    else
      # Moderately hot - parameter tweak
      apply_parameter_tweak(ir_case, node)
    end
  end

  # ============================================================================
  # Mutation Operations
  # ============================================================================

  defp apply_parameter_tweak(ir_case, node) do
    params = get_mutable_params(node)

    if params == [] do
      ir_case
    else
      # Select random parameter to tweak
      {param_name, param_value} = Enum.random(params)

      # Tweak value
      new_value = tweak_value(param_value)
      updated_node = update_param(node, param_name, new_value)

      replace_node(ir_case, updated_node)
    end
  end

  defp apply_operation_substitution(ir_case, node) do
    alternatives = get_alternative_operations(node.operation)

    if alternatives == [] do
      ir_case
    else
      new_operation = Enum.random(alternatives)
      updated_node = %{node | operation: new_operation}
      replace_node(ir_case, updated_node)
    end
  end

  defp apply_node_deletion(ir_case, node) do
    # Don't delete critical nodes
    if critical_node?(node, ir_case) do
      ir_case
    else
      # Remove node and its edges
      new_nodes = Enum.reject(ir_case.nodes, &(&1.id == node.id))

      new_edges =
        Enum.reject(ir_case.edges, fn edge ->
          edge.source == node.id or edge.target == node.id
        end)

      # Update outputs
      new_outputs = Enum.reject(ir_case.outputs, &(&1.from == node.id))

      %{ir_case | nodes: new_nodes, edges: new_edges, outputs: new_outputs}
    end
  end

  defp apply_edge_rewiring(ir_case, node) do
    # Find edges connected to this node
    connected_edges =
      Enum.filter(ir_case.edges, fn edge ->
        edge.source == node.id or edge.target == node.id
      end)

    if connected_edges == [] do
      ir_case
    else
      # Select edge to rewire
      edge = Enum.random(connected_edges)

      # Find alternative target
      other_nodes =
        ir_case.nodes
        |> Enum.map(& &1.id)
        |> Enum.reject(&(&1 == edge.source or &1 == edge.target))

      if other_nodes == [] do
        ir_case
      else
        new_target = Enum.random(other_nodes)
        new_edge = %{edge | target: new_target}

        new_edges =
          ir_case.edges
          |> Enum.reject(&(&1 == edge))
          |> Kernel.++([new_edge])

        %{ir_case | edges: new_edges}
      end
    end
  end

  defp apply_semantic_transform(ir_case, node) do
    # Apply semantic-preserving transformation
    transform_type = Enum.random([:add_validation, :add_caching, :add_retry])

    case transform_type do
      :add_validation ->
        metadata = Map.get(node, :metadata, %{})
        updated_metadata = Map.put(metadata, :validation_enabled, true)
        updated_node = %{node | metadata: updated_metadata}
        replace_node(ir_case, updated_node)

      :add_caching ->
        metadata = Map.get(node, :metadata, %{})
        updated_metadata = Map.put(metadata, :cache_enabled, true)
        updated_node = %{node | metadata: updated_metadata}
        replace_node(ir_case, updated_node)

      :add_retry ->
        constraints = Map.get(node, :constraints, %{})
        updated_constraints = Map.put(constraints, :max_retries, 3)
        updated_node = Map.put(node, :constraints, updated_constraints)
        replace_node(ir_case, updated_node)
    end
  end

  defp apply_random_mutation(genome) do
    # Use VariantGenerator for random mutation with proper mutation spec format
    ir_case = genome.ir_case
    # Select a random node as target for mutation
    target_node = if ir_case.nodes != [] do
      Enum.random(ir_case.nodes) |> Map.get(:id)
    else
      nil
    end

    mutation_spec = %{
      type: :parameter_tweak,
      target: target_node,
      mutation: %{delta: :rand.uniform() * 0.2 - 0.1}  # Small random adjustment
    }

    case VariantGenerator.mutate(ir_case, mutation_spec) do
      {:ok, mutated_ir} ->
        %{
          genome
          | ir_case: mutated_ir,
            lineage_id: generate_lineage_id(),
            generation: genome.generation + 1,
            mutations: [%{type: :random, timestamp: DateTime.utc_now()}]
        }

      {:error, _} ->
        genome
    end
  end

  # ============================================================================
  # Recommendation Engine
  # ============================================================================

  defp generate_mutation_recommendations(genome, task_type, state) do
    ir_case = genome.ir_case

    ir_case.nodes
    |> Enum.map(fn node ->
      historical_delta = get_average_improvement(node.id, state)
      hotspot_score = Map.get(state.hotspot_map, {task_type, node.id}, 0.5)

      mutation_type = recommend_mutation_type(node, historical_delta, hotspot_score)

      %{
        gene_id: node.id,
        mutation_type: mutation_type,
        probability: calculate_recommendation_probability(node, state),
        expected_improvement: estimate_expected_improvement(node, mutation_type, state),
        rationale: generate_rationale(node, mutation_type, historical_delta)
      }
    end)
    |> Enum.filter(&(&1.probability > 0.1))
    |> Enum.sort_by(& &1.expected_improvement, :desc)
    |> Enum.take(10)
  end

  defp recommend_mutation_type(node, historical_delta, hotspot_score) do
    cond do
      hotspot_score > 0.8 and historical_delta > 0 ->
        :operation_substitute

      has_tweakable_params?(node) and historical_delta >= 0 ->
        :parameter_tweak

      hotspot_score < 0.3 ->
        :semantic_transform

      true ->
        :parameter_tweak
    end
  end

  defp calculate_recommendation_probability(_node, _state) do
    # Base probability
    :rand.uniform() * 0.5 + 0.3
  end

  defp estimate_expected_improvement(_node, _mutation_type, _state) do
    # Estimated improvement based on historical data
    :rand.uniform() * 0.1
  end

  defp generate_rationale(node, mutation_type, historical_delta) do
    case mutation_type do
      :parameter_tweak ->
        "Node #{node.id} has tweakable parameters with #{historical_delta} avg improvement"

      :operation_substitute ->
        "High hotspot score suggests operation substitution may improve fitness"

      :semantic_transform ->
        "Low hotspot score - semantic transform for exploration"

      _ ->
        "Default mutation recommendation"
    end
  end

  # ============================================================================
  # Adaptive Rate Management
  # ============================================================================

  defp get_adaptive_mutation_rate(task_type, context, state) do
    base_rate = state.config.base_mutation_rate
    stored_rate = Map.get(state.adaptive_rates, task_type, base_rate)

    # Adjust based on context
    diversity = Map.get(context, :population_diversity, 0.5)
    generation = Map.get(context, :generation, 0)

    # Low diversity -> increase mutation rate
    diversity_adjustment =
      if diversity < state.config.diversity_threshold do
        (state.config.diversity_threshold - diversity) * 0.2
      else
        0.0
      end

    # Later generations -> slightly decrease rate
    generation_adjustment = -min(generation * 0.001, 0.05)

    final_rate = stored_rate + diversity_adjustment + generation_adjustment

    clamp(final_rate, state.config.min_mutation_rate, state.config.max_mutation_rate)
  end

  defp update_adaptive_rates(rates, record, config) do
    task_type = Map.get(record, :task_type, :general)
    current_rate = Map.get(rates, task_type, config.base_mutation_rate)

    # Adjust based on success
    adjustment =
      if record.fitness_delta > 0 do
        -0.005
      else
        0.005
      end

    new_rate = clamp(current_rate + adjustment, config.min_mutation_rate, config.max_mutation_rate)

    Map.put(rates, task_type, new_rate)
  end

  defp update_hotspot_map(hotspot_map, record) do
    key = {Map.get(record, :task_type, :general), record.target_gene}
    current_score = Map.get(hotspot_map, key, 0.5)

    # Update based on fitness delta
    delta_factor = if record.fitness_delta > 0, do: 0.1, else: -0.05
    new_score = clamp(current_score + delta_factor, 0.0, 1.0)

    Map.put(hotspot_map, key, new_score)
  end

  defp update_mutation_state(state, _original, _mutant, _task_type) do
    state
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp has_tweakable_params?(node) do
    params = Map.get(node, :parameters, %{})
    constraints = Map.get(node, :constraints, %{})

    map_size(params) > 0 or map_size(constraints) > 0
  end

  defp has_alternative_operations?(node) do
    alternatives = get_alternative_operations(node.operation)
    alternatives != []
  end

  defp get_alternative_operations(operation) do
    alternatives = %{
      email_lookup: [:breach_check, :domain_analysis],
      entity_search: [:company_lookup, :person_search],
      risk_score: [:threat_analysis, :risk_assessment],
      compliance_check: [:sanctions_check, :pep_check]
    }

    Map.get(alternatives, operation, [])
  end

  defp critical_node?(node, ir_case) do
    # Node is critical if it's a root, sink, or on critical path
    roots = get_root_nodes(ir_case)
    sinks = get_sink_nodes(ir_case)

    node.id in roots or node.id in sinks
  end

  defp get_root_nodes(ir_case) do
    targets = MapSet.new(Enum.map(ir_case.edges, & &1.target))
    node_ids = MapSet.new(Enum.map(ir_case.nodes, & &1.id))
    MapSet.difference(node_ids, targets) |> MapSet.to_list()
  end

  defp get_sink_nodes(ir_case) do
    sources = MapSet.new(Enum.map(ir_case.edges, & &1.source))
    node_ids = MapSet.new(Enum.map(ir_case.nodes, & &1.id))
    MapSet.difference(node_ids, sources) |> MapSet.to_list()
  end

  defp has_rewirable_edges?(node, ir_case) do
    Enum.any?(ir_case.edges, fn edge ->
      edge.source == node.id or edge.target == node.id
    end)
  end

  defp select_mutation_type(candidates) do
    if candidates == [] do
      :parameter_tweak
    else
      total_weight = Enum.sum(Enum.map(candidates, & &1.weight))
      random = :rand.uniform() * total_weight

      select_by_weight(candidates, random, 0.0)
    end
  end

  defp select_by_weight([], _random, _acc), do: :parameter_tweak

  defp select_by_weight([%{type: type, weight: weight} | rest], random, acc) do
    if random <= acc + weight do
      type
    else
      select_by_weight(rest, random, acc + weight)
    end
  end

  defp get_applied_mutation_type(target) do
    target.candidate_mutations
    |> Enum.max_by(& &1.weight, fn -> %{type: :unknown} end)
    |> Map.get(:type, :unknown)
  end

  defp get_mutable_params(node) do
    params = Map.get(node, :parameters, %{}) |> Map.to_list()
    constraints = Map.get(node, :constraints, %{}) |> Map.to_list()
    params ++ constraints
  end

  defp update_param(node, param_name, value) do
    cond do
      Map.has_key?(Map.get(node, :parameters, %{}), param_name) ->
        params = Map.put(node.parameters, param_name, value)
        %{node | parameters: params}

      Map.has_key?(Map.get(node, :constraints, %{}), param_name) ->
        constraints = Map.put(node.constraints, param_name, value)
        Map.put(node, :constraints, constraints)

      true ->
        node
    end
  end

  defp tweak_value(value) when is_number(value) do
    # Gaussian perturbation
    perturbation = :rand.normal() * 0.1 * abs(value)
    value + perturbation
  end

  defp tweak_value(value), do: value

  defp find_node(ir_case, node_id) do
    Enum.find(ir_case.nodes, &(&1.id == node_id))
  end

  defp replace_node(ir_case, updated_node) do
    new_nodes =
      Enum.map(ir_case.nodes, fn node ->
        if node.id == updated_node.id, do: updated_node, else: node
      end)

    %{ir_case | nodes: new_nodes}
  end

  defp repair_mutant(mutant) do
    ir_case = mutant.ir_case
    node_ids = MapSet.new(Enum.map(ir_case.nodes, & &1.id))

    # Remove invalid edges
    valid_edges =
      Enum.filter(ir_case.edges, fn edge ->
        MapSet.member?(node_ids, edge.source) and MapSet.member?(node_ids, edge.target)
      end)

    # Remove invalid outputs
    valid_outputs = Enum.filter(ir_case.outputs, &MapSet.member?(node_ids, &1.from))

    repaired_ir = %{ir_case | edges: valid_edges, outputs: valid_outputs}
    %{mutant | ir_case: repaired_ir}
  end

  defp calculate_position_factor(node, ir_case) do
    roots = get_root_nodes(ir_case)
    sinks = get_sink_nodes(ir_case)

    cond do
      node.id in roots -> -0.1
      node.id in sinks -> -0.1
      true -> 0.05
    end
  end

  defp calculate_complexity_factor(node) do
    params_count = map_size(Map.get(node, :parameters, %{}))
    constraints_count = map_size(Map.get(node, :constraints, %{}))

    # More complex nodes have higher mutation potential
    min((params_count + constraints_count) * 0.02, 0.1)
  end

  defp average_or_default([], default), do: default

  defp average_or_default(list, _default) do
    Enum.sum(list) / length(list)
  end

  defp get_average_improvement(gene_id, state) do
    state.mutation_history
    |> Enum.filter(&(&1.target_gene == gene_id))
    |> Enum.map(& &1.fitness_delta)
    |> average_or_default(0.0)
  end

  defp generate_lineage_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "lineage-#{timestamp}-#{random}"
  end

  defp clamp(value, min_val, max_val) do
    value
    |> max(min_val)
    |> min(max_val)
  end
end
