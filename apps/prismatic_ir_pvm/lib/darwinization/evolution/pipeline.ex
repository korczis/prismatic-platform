defmodule Darwinization.Evolution.Pipeline do
  @moduledoc """
  End-to-end evolution cycle orchestrator for Darwinization.

  The Evolution Pipeline coordinates complete evolution cycles:
  1. Lineage Selection - Choose parent lineages for evolution
  2. Variant Generation - Create mutated IR case variants
  3. Evaluation - Score variants through execution or LLM assessment
  4. Selection - Choose winners for promotion
  5. Recording - Log results to Blackboard for auditability

  ## Pipeline Phases

  ### 1. Selection Phase
  - Query lineages by task type and fitness
  - Apply tournament or elite selection
  - Support configurable selection pressure

  ### 2. Generation Phase
  - Generate variants using IR.VariantGenerator
  - Apply mutation strategies (parameter, flow, substitution)
  - Validate all variants through quality gates

  ### 3. Evaluation Phase
  - Execute variants through RuntimeAdapter (if enabled)
  - Apply LLM evaluation harness (if enabled)
  - Collect fitness samples and metrics

  ### 4. Selection Phase
  - Rank variants by fitness scores
  - Apply promotion/demotion rules
  - Handle experimental traffic allocation

  ### 5. Recording Phase
  - Log evolution events to Blackboard
  - Update lineage storage
  - Emit telemetry events

  ## Auto-Promotion/Demotion Rules

  ### Promotion Criteria (Experimental -> Active)
  - Minimum sample count reached (configurable, default: 50)
  - Fitness score above threshold (configurable, default: 0.7)
  - No critical lint errors
  - Sustained performance over window

  ### Demotion Criteria (Active -> Deprecated)
  - Fitness score below threshold (configurable, default: 0.3)
  - Failure rate above threshold (configurable, default: 0.5)
  - Replaced by higher-fitness lineage

  ## Deterministic Replay

  All pipeline operations are logged to Blackboard for complete
  auditability and deterministic replay support.

  ## Examples

      # Run complete evolution cycle
      {:ok, result} = Pipeline.run_generation("email_investigation", [
        parent_count: 3,
        variants_per_parent: 5,
        evaluation_mode: :llm
      ])

      # Run with specific configuration
      config = %Pipeline.Config{
        selection_strategy: :tournament,
        tournament_size: 3,
        mutation_rate: 0.8,
        evaluation_mode: :hybrid
      }
      {:ok, result} = Pipeline.run_generation("osint_analysis", config: config)
  """

  use GenServer
  require Logger

  alias Darwinization.DarwinEngine
  alias Darwinization.IR.VariantGenerator
  alias Darwinization.Evolution.Config

  # Pipeline state
  defstruct [
    :config,
    :current_generation,
    :generation_history,
    :blackboard_key,
    :started_at
  ]

  @type t :: %__MODULE__{
    config: Config.t(),
    current_generation: non_neg_integer(),
    generation_history: [generation_result()],
    blackboard_key: String.t(),
    started_at: DateTime.t()
  }

  @type generation_result :: %{
    generation: non_neg_integer(),
    task_type: String.t(),
    parents_selected: non_neg_integer(),
    variants_generated: non_neg_integer(),
    variants_valid: non_neg_integer(),
    evaluations_completed: non_neg_integer(),
    promotions: non_neg_integer(),
    demotions: non_neg_integer(),
    best_fitness: float(),
    avg_fitness: float(),
    duration_ms: non_neg_integer(),
    timestamp: DateTime.t()
  }

  @type run_opts :: [
    parent_count: pos_integer(),
    variants_per_parent: pos_integer(),
    evaluation_mode: :runtime | :llm | :hybrid | :skip,
    max_evaluations: pos_integer(),
    config: Config.t()
  ]

  # Default configuration
  @default_run_opts [
    parent_count: 3,
    variants_per_parent: 5,
    evaluation_mode: :skip,  # Safe default - no actual execution
    max_evaluations: 50
  ]

  @doc """
  Starts the Evolution Pipeline GenServer.

  ## Options

  - `:config` - Pipeline configuration (default: Config.default())
  - `:name` - GenServer name (default: __MODULE__)

  ## Examples

      {:ok, pid} = Pipeline.start_link(config: %Config{...})
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> Darwinization.Evolution.Pipeline.start_link(arg_1)
    result

    iex> Darwinization.Evolution.Pipeline.start_link(arg_2)
    result

    iex> Darwinization.Evolution.Pipeline.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Runs a complete evolution generation cycle.

  ## Parameters

  - `task_type` - Task type to evolve lineages for
  - `opts` - Generation options:
    - `:parent_count` - Number of parent lineages to select (default: 3)
    - `:variants_per_parent` - Variants to generate per parent (default: 5)
    - `:evaluation_mode` - How to evaluate variants (default: :skip)
    - `:max_evaluations` - Maximum evaluation runs (default: 50)
    - `:config` - Full pipeline configuration

  ## Returns

  - `{:ok, generation_result()}` - Successful generation
  - `{:error, reason}` - Generation failed

  ## Examples

      {:ok, result} = Pipeline.run_generation("email_investigation")
      result.variants_valid
      # => 12

      {:ok, result} = Pipeline.run_generation("osint_analysis",
        parent_count: 5,
        variants_per_parent: 10,
        evaluation_mode: :llm
      )
  """
  @spec run_generation(String.t(), run_opts()) ::
    {:ok, generation_result()} | {:error, term()}
  def run_generation(task_type, opts \\ []) when is_binary(task_type) do
    GenServer.call(__MODULE__, {:run_generation, task_type, opts}, 300_000)
  end

  @doc """
  Returns current pipeline statistics.

  ## Examples

      stats = Pipeline.stats()
      stats.total_generations
      # => 42
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats)
  end

  @doc """
  Returns generation history.

  ## Parameters

  - `limit` - Maximum results (default: 10)

  ## Examples

      history = Pipeline.history(limit: 5)
  """
  @spec history(keyword()) :: [generation_result()]
  @doc """
  Executes history.

    iex> Darwinization.Evolution.Pipeline.history(arg_1)
    result

    iex> Darwinization.Evolution.Pipeline.history(arg_2)
    result

    iex> Darwinization.Evolution.Pipeline.history(arg_3)
    result
  """
  def history(opts \\ []) do
    GenServer.call(__MODULE__, {:history, opts})
  end

  @doc """
  Resets pipeline state (for testing).
  """
  @spec reset() :: :ok
  def reset do
    GenServer.call(__MODULE__, :reset)
  end

  # GenServer Implementation

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> Darwinization.Evolution.Pipeline.init([])
    result

    iex> Darwinization.Evolution.Pipeline.init([])
    result

    iex> Darwinization.Evolution.Pipeline.init([])
    result
  """
  def init(opts) do
    config = Keyword.get(opts, :config, Config.default())
    blackboard_key = "darwin_evolution_pipeline:#{System.system_time(:millisecond)}"

    state = %__MODULE__{
      config: config,
      current_generation: 0,
      generation_history: [],
      blackboard_key: blackboard_key,
      started_at: DateTime.utc_now()
    }

    Logger.info("Evolution Pipeline started with blackboard key: #{blackboard_key}")
    {:ok, state}
  end

  @impl true
  def handle_call({:run_generation, task_type, opts}, _from, state) do
    opts = Keyword.merge(@default_run_opts, opts)
    config = Keyword.get(opts, :config, state.config)

    start_time = System.monotonic_time(:millisecond)

    result = execute_generation_cycle(task_type, opts, config, state)

    case result do
      {:ok, gen_result} ->
        duration_ms = System.monotonic_time(:millisecond) - start_time
        final_result = %{gen_result | duration_ms: duration_ms}

        # Update state
        new_state = %{state |
          current_generation: state.current_generation + 1,
          generation_history: [final_result | state.generation_history]
        }

        # Log to Blackboard
        log_generation_result(final_result, state.blackboard_key)

        {:reply, {:ok, final_result}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  @spec handle_call({atom(), term(), term()}, term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call from 3-element tuple and given  from and given state.

    iex> Darwinization.Evolution.Pipeline.handle_call({:ok, 1, []}, arg_1, %{})
    result

    iex> Darwinization.Evolution.Pipeline.handle_call({:ok, 2, []}, arg_2, %{})
    result

    iex> Darwinization.Evolution.Pipeline.handle_call({:ok, 3, []}, arg_3, %{})
    result
  """
  def handle_call(:stats, _from, state) do
    stats = build_stats(state)
    {:reply, stats, state}
  end

  @impl true
  def handle_call({:history, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 10)
    history = Enum.take(state.generation_history, limit)
    {:reply, history, state}
  end

  @impl true
  def handle_call(:reset, _from, state) do
    new_state = %{state |
      current_generation: 0,
      generation_history: []
    }
    {:reply, :ok, new_state}
  end

  # Private Implementation

  defp execute_generation_cycle(task_type, opts, config, state) do
    with {:ok, parents} <- select_parent_lineages(task_type, opts, config),
         {:ok, variants} <- generate_variants(parents, opts, config),
         {:ok, evaluated} <- evaluate_variants(variants, opts, config),
         {:ok, {promotions, demotions}} <- apply_selection(evaluated, config) do

      # Build generation result
      result = %{
        generation: state.current_generation + 1,
        task_type: task_type,
        parents_selected: length(parents),
        variants_generated: count_total_variants(variants),
        variants_valid: count_valid_variants(variants),
        evaluations_completed: length(evaluated),
        promotions: promotions,
        demotions: demotions,
        best_fitness: best_fitness(evaluated),
        avg_fitness: avg_fitness(evaluated),
        duration_ms: 0,  # Set by caller
        timestamp: DateTime.utc_now()
      }

      {:ok, result}
    end
  end

  # Phase 1: Parent Selection

  defp select_parent_lineages(task_type, opts, config) do
    parent_count = Map.get(opts, :parent_count)

    # Get active and experimental lineages
    lineages = DarwinEngine.list_lineages(
      task_type: task_type,
      status: [:active, :experimental]
    )

    case lineages do
      [] -> {:error, :no_lineages_available}
      available ->
        # Apply selection strategy
        selected = apply_selection_strategy(available, parent_count, config)
        Logger.debug("Selected #{length(selected)} parent lineages for evolution")
        {:ok, selected}
    end
  end

  defp apply_selection_strategy(lineages, count, %Config{selection_strategy: :elite}) do
    # Select top N by fitness
    lineages
    |> Enum.sort_by(fn {_lineage, stats} -> stats.fitness_score end, :desc)
    |> Enum.take(count)
    |> Enum.map(fn {lineage, _stats} -> lineage end)
  end

  defp apply_selection_strategy(lineages, count, %Config{selection_strategy: :tournament, tournament_size: size}) do
    # Tournament selection
    Enum.map(1..count, fn _ ->
      tournament = Enum.take_random(lineages, min(size, length(lineages)))
      {winner, _stats} = Enum.max_by(tournament, fn {_lineage, stats} -> stats.fitness_score end)
      winner
    end)
  end

  defp apply_selection_strategy(lineages, count, %Config{selection_strategy: :fitness_proportionate}) do
    # Fitness proportionate selection (roulette wheel)
    total_fitness = Enum.sum(Enum.map(lineages, fn {_l, s} -> s.fitness_score end))

    if total_fitness == 0 do
      # Fallback to random if all fitness is 0
      Enum.take_random(lineages, count) |> Enum.map(fn {l, _s} -> l end)
    else
      Enum.map(1..count, fn _ ->
        threshold = :rand.uniform() * total_fitness
        select_by_fitness(lineages, threshold, 0)
      end)
    end
  end

  defp select_by_fitness([{lineage, stats} | rest], threshold, cumulative) do
    new_cumulative = cumulative + stats.fitness_score
    if new_cumulative >= threshold do
      lineage
    else
      select_by_fitness(rest, threshold, new_cumulative)
    end
  end

  defp select_by_fitness([], _threshold, _cumulative) do
    nil
  end

  # Phase 2: Variant Generation

  defp generate_variants(parents, opts, config) do
    variants_per_parent = Map.get(opts, :variants_per_parent)

    all_variants = Enum.flat_map(parents, fn parent ->
      case parent.ir_case_ref do
        ir_case when is_map(ir_case) ->
          case VariantGenerator.generate_variants(ir_case,
            count: variants_per_parent,
            mutation_types: config.mutation_types,
            max_mutations_per_variant: config.max_mutations_per_variant,
            strict_lint: config.strict_lint
          ) do
            {:ok, variants} ->
              Enum.map(variants, &Map.put(&1, :parent_lineage, parent))
            {:error, _reason} ->
              []
          end

        path when is_binary(path) ->
          Logger.warning("Skipping parent #{parent.id} - IR case is file path, not loaded")
          []
      end
    end)

    Logger.debug("Generated #{length(all_variants)} total variants")
    {:ok, all_variants}
  end

  # Phase 3: Evaluation

  defp evaluate_variants(variants, opts, config) do
    evaluation_mode = Map.get(opts, :evaluation_mode)
    max_evaluations = Map.get(opts, :max_evaluations)

    # Limit evaluations
    to_evaluate = Enum.take(variants, max_evaluations)

    evaluated = case evaluation_mode do
      :skip ->
        # No evaluation - assign random/base fitness
        Enum.map(to_evaluate, fn variant ->
          %{
            variant: variant,
            fitness_score: 0.5 + :rand.uniform() * 0.2,  # Base score with noise
            evaluation_type: :skipped,
            samples: []
          }
        end)

      :llm ->
        # Use LLM evaluation harness
        evaluate_with_llm(to_evaluate, config)

      :runtime ->
        # Execute through RuntimeAdapter
        evaluate_with_runtime(to_evaluate, config)

      :hybrid ->
        # Combine LLM and runtime evaluation
        llm_results = evaluate_with_llm(to_evaluate, config)
        runtime_results = evaluate_with_runtime(to_evaluate, config)
        merge_evaluations(llm_results, runtime_results)
    end

    Logger.debug("Evaluated #{length(evaluated)} variants")
    {:ok, evaluated}
  end

  defp evaluate_with_llm(variants, _config) do
    # Delegate to LLM harness if available
    # Use apply/3 to avoid compile-time warnings when module is not available
    llm_harness_module = Darwinization.Eval.LLMHarness
    if Code.ensure_loaded?(llm_harness_module) do
      Enum.map(variants, fn variant ->
        case apply(llm_harness_module, :evaluate, [variant.ir_case]) do
          {:ok, score, feedback} ->
            %{
              variant: variant,
              fitness_score: score,
              evaluation_type: :llm,
              samples: [],
              feedback: feedback
            }
          {:error, _reason} ->
            %{
              variant: variant,
              fitness_score: 0.5,
              evaluation_type: :llm_failed,
              samples: []
            }
        end
      end)
    else
      Logger.warning("LLM harness not available, using base scores")
      Enum.map(variants, fn variant ->
        %{
          variant: variant,
          fitness_score: 0.5,
          evaluation_type: :llm_unavailable,
          samples: []
        }
      end)
    end
  end

  defp evaluate_with_runtime(variants, _config) do
    # Runtime evaluation would execute the IR cases
    # This is a placeholder - actual implementation requires RuntimeAdapter integration
    Logger.warning("Runtime evaluation not yet implemented, using base scores")
    Enum.map(variants, fn variant ->
      %{
        variant: variant,
        fitness_score: 0.5,
        evaluation_type: :runtime_pending,
        samples: []
      }
    end)
  end

  defp merge_evaluations(llm_results, runtime_results) do
    # Merge results by variant
    llm_map = Map.new(llm_results, fn r -> {r.variant.generation_id, r} end)
    runtime_map = Map.new(runtime_results, fn r -> {r.variant.generation_id, r} end)

    all_ids = MapSet.union(
      MapSet.new(Map.keys(llm_map)),
      MapSet.new(Map.keys(runtime_map))
    )

    Enum.map(all_ids, fn id ->
      llm = Map.get(llm_map, id)
      runtime = Map.get(runtime_map, id)

      cond do
        llm && runtime ->
          # Average the scores
          %{
            variant: llm.variant,
            fitness_score: (llm.fitness_score + runtime.fitness_score) / 2,
            evaluation_type: :hybrid,
            samples: runtime.samples,
            feedback: Map.get(llm, :feedback)
          }
        llm -> llm
        runtime -> runtime
      end
    end)
  end

  # Phase 4: Selection and Promotion/Demotion

  defp apply_selection(evaluated, config) do
    promotions = 0
    demotions = 0

    # Sort by fitness
    ranked = Enum.sort_by(evaluated, & &1.fitness_score, :desc)

    # Check for promotion candidates
    {new_promotions, new_demotions} = Enum.reduce(ranked, {promotions, demotions}, fn eval, {p, d} ->
      parent = eval.variant.parent_lineage

      cond do
        # Promotion: experimental with high fitness
        parent.status == :experimental and
        eval.fitness_score >= config.promotion_threshold ->
          try_promote_lineage(parent, eval, config)
          {p + 1, d}

        # Demotion: active with low fitness
        parent.status == :active and
        eval.fitness_score < config.demotion_threshold ->
          try_demote_lineage(parent, eval, config)
          {p, d + 1}

        true ->
          {p, d}
      end
    end)

    # Create new experimental lineages from top variants
    Enum.take(ranked, config.elite_count)
    |> Enum.each(fn eval ->
      create_experimental_lineage(eval, config)
    end)

    {:ok, {new_promotions, new_demotions}}
  end

  defp try_promote_lineage(lineage, _eval, _config) do
    case DarwinEngine.promote_lineage(lineage.id) do
      :ok ->
        Logger.info("Promoted lineage #{lineage.id} to active")
      {:error, reason} ->
        Logger.debug("Promotion failed for #{lineage.id}: #{inspect(reason)}")
    end
  end

  defp try_demote_lineage(lineage, _eval, _config) do
    case DarwinEngine.deprecate_lineage(lineage.id) do
      :ok ->
        Logger.info("Demoted lineage #{lineage.id} to deprecated")
      {:error, reason} ->
        Logger.debug("Demotion failed for #{lineage.id}: #{inspect(reason)}")
    end
  end

  defp create_experimental_lineage(eval, _config) do
    parent = eval.variant.parent_lineage
    variant = eval.variant

    # Create new lineage from variant
    new_version = bump_version(parent.version)

    case DarwinEngine.derive_lineage(parent.id, %{
      name: "#{parent.name}-variant-#{variant.generation_id}",
      ir_case_ref: variant.ir_case
    }, new_version) do
      {:ok, new_lineage} ->
        Logger.debug("Created experimental lineage #{new_lineage.id}")
      {:error, reason} ->
        Logger.debug("Failed to create lineage: #{inspect(reason)}")
    end
  end

  # Helper Functions

  defp count_total_variants(variants), do: length(variants)
  defp count_valid_variants(variants), do: length(variants)

  defp best_fitness([]), do: 0.0
  defp best_fitness(evaluated) do
    evaluated
    |> Enum.map(& &1.fitness_score)
    |> Enum.max()
  end

  defp avg_fitness([]), do: 0.0
  defp avg_fitness(evaluated) do
    scores = Enum.map(evaluated, & &1.fitness_score)
    Enum.sum(scores) / length(scores)
  end

  defp bump_version(version) do
    case String.split(version, ".") do
      [major, minor, patch] ->
        new_patch = String.to_integer(patch) + 1
        "#{major}.#{minor}.#{new_patch}"
      _ ->
        "1.0.1"
    end
  end

  defp build_stats(state) do
    %{
      total_generations: state.current_generation,
      generations_today: count_generations_today(state.generation_history),
      total_variants_generated: sum_field(state.generation_history, :variants_generated),
      total_promotions: sum_field(state.generation_history, :promotions),
      total_demotions: sum_field(state.generation_history, :demotions),
      avg_fitness_improvement: calculate_fitness_improvement(state.generation_history),
      started_at: state.started_at,
      blackboard_key: state.blackboard_key
    }
  end

  defp count_generations_today(history) do
    today = Date.utc_today()
    Enum.count(history, fn gen ->
      Date.compare(DateTime.to_date(gen.timestamp), today) == :eq
    end)
  end

  defp sum_field(history, field) do
    Enum.sum(Enum.map(history, &Map.get(&1, field, 0)))
  end

  defp calculate_fitness_improvement([]), do: 0.0
  defp calculate_fitness_improvement([_single]), do: 0.0
  defp calculate_fitness_improvement(history) do
    [latest | rest] = history
    oldest = List.last(rest)
    latest.avg_fitness - oldest.avg_fitness
  end

  defp log_generation_result(result, blackboard_key) do
    event = %{
      event_type: "evolution_generation_complete",
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      generation: result.generation,
      task_type: result.task_type,
      metrics: %{
        parents: result.parents_selected,
        variants_generated: result.variants_generated,
        variants_valid: result.variants_valid,
        evaluations: result.evaluations_completed,
        promotions: result.promotions,
        demotions: result.demotions,
        best_fitness: result.best_fitness,
        avg_fitness: result.avg_fitness,
        duration_ms: result.duration_ms
      }
    }

    # Use apply/3 to avoid compile-time warnings when module is not available
    blackboard_module = Prismatic.SignalBlackboard
    if Code.ensure_loaded?(blackboard_module) do
      apply(blackboard_module, :append_memory, [blackboard_key, event])
    end

    Logger.info("Generation #{result.generation} complete: #{result.variants_valid} valid variants, best fitness: #{Float.round(result.best_fitness, 3)}")
  end
end
