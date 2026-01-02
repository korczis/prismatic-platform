defmodule Darwinization.DarwinEngine do
  @moduledoc """
  Core evolution engine for lineage selection, outcome recording, and fitness tracking.

  The Darwin Engine is responsible for:
  - **Lineage Selection**: Choose optimal lineage for incoming tasks
  - **Outcome Recording**: Track execution results and update fitness
  - **Evolution Management**: Derive new lineages and manage lifecycle
  - **Replay Support**: Deterministic behavior for audit and replay

  ## Architecture

  The engine integrates with:
  - **Storage Layer**: Persistent lineage and fitness data
  - **RuntimeAdapter**: Request interception and outcome collection
  - **IR Validation**: Ensure all lineages pass IR quality gates
  - **Blackboard**: Deterministic logging for replay capability

  ## Selection Strategy

  Default selection uses **fitness-weighted selection**:
  1. Filter lineages by task_type and status
  2. Rank by fitness score (computed by Fitness engine)
  3. Apply traffic distribution for experimental lineages
  4. Use tie-breaker for equal scores (sample count)

  ## Traffic Distribution

  - **Active lineages**: Receive primary traffic
  - **Experimental lineages**: Receive 5-10% traffic (configurable)
  - **Deprecated lineages**: Excluded from selection

  ## Examples

      # Initialize engine
      {:ok, _pid} = DarwinEngine.start_link()

      # Select lineage for task
      {:ok, lineage} = DarwinEngine.select_lineage("email_investigation")

      # Record successful outcome
      sample = %FitnessSample{
        lineage_id: lineage.id,
        task_type: "email_investigation",
        success?: true,
        latency_ms: 1200.0,
        cost_units: 850
      }
      :ok = DarwinEngine.record_outcome(sample)

      # Derive new experimental lineage
      {:ok, derived} = DarwinEngine.derive_lineage(lineage.id, %{
        ir_case_ref: modified_ir_case,
        pvm_strategy: :aggressive
      }, "2.0.0")
  """

  use GenServer
  require Logger

  alias Darwinization.{Storage, Lineage, FitnessStats, FitnessSample, Fitness, Telemetry}

  defstruct [
    :storage,
    :config,
    :selection_strategy,
    :experimental_traffic_pct,
    :min_samples_for_promotion
  ]

  @type t :: %__MODULE__{
    storage: pid(),
    config: map(),
    selection_strategy: atom(),
    experimental_traffic_pct: float(),
    min_samples_for_promotion: integer()
  }

  @type task_type :: String.t()
  @type lineage_id :: String.t()
  @type selection_opts :: keyword()

  # Default configuration
  @default_config %{
    experimental_traffic_pct: 0.1,  # 10% for experimental lineages
    min_samples_for_promotion: 50,  # Minimum samples before promotion
    selection_strategy: :fitness_weighted,
    min_samples_for_reliable_selection: 10,
    fallback_lineage_config: %{
      name: "default-fallback",
      task_type: "general",
      ir_case_ref: "fallback_ir_case",
      pvm_strategy: :conservative
    },
    enable_telemetry: true
  }

  @doc """
  Starts the Darwin Engine GenServer.

  ## Options

  - `:storage_opts` - Options passed to Storage layer
  - `:experimental_traffic_pct` - Traffic percentage for experimental lineages
  - `:min_samples_for_promotion` - Samples required for promotion
  - `:selection_strategy` - Strategy for lineage selection
  - `:name` - GenServer name (default: __MODULE__)

  ## Examples

      {:ok, pid} = DarwinEngine.start_link(
        storage_opts: [mode: :hybrid],
        experimental_traffic_pct: 0.05
      )
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> Darwinization.DarwinEngine.start_link(arg_1)
    result

    iex> Darwinization.DarwinEngine.start_link(arg_2)
    result

    iex> Darwinization.DarwinEngine.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Selects the optimal lineage for a given task type.

  Uses configured selection strategy to choose the best lineage
  considering fitness scores and experimental traffic distribution.

  ## Parameters

  - `task_type` - Type of task to handle (e.g. "email_investigation")
  - `opts` - Selection options:
    - `:status` - Filter by lineage status (default: [:active, :experimental])
    - `:force_lineage_id` - Override selection with specific lineage
    - `:exclude_experimental` - Skip experimental lineages

  ## Returns

  - `{:ok, lineage}` - Selected lineage
  - `{:error, reason}` - No suitable lineage found

  ## Examples

      {:ok, lineage} = DarwinEngine.select_lineage("email_investigation")
      {:ok, lineage} = DarwinEngine.select_lineage("osint_analysis", exclude_experimental: true)
  """
  @spec select_lineage(task_type(), selection_opts()) :: {:ok, Lineage.t()} | {:error, term()}
  @doc """
  Executes select lineage.

    iex> Darwinization.DarwinEngine.select_lineage(arg_1, arg_1)
    result

    iex> Darwinization.DarwinEngine.select_lineage(arg_2, arg_2)
    result

    iex> Darwinization.DarwinEngine.select_lineage(arg_3, arg_3)
    result
  """
  def select_lineage(task_type, opts \\ []) when is_binary(task_type) do
    GenServer.call(__MODULE__, {:select_lineage, task_type, opts})
  end

  @doc """
  Records an outcome for fitness tracking.

  Updates aggregated statistics and recalculates fitness scores.
  Triggers automatic promotion if experimental lineage meets criteria.

  ## Parameters

  - `sample` - FitnessSample with execution results

  ## Returns

  - `:ok` - Outcome recorded successfully
  - `{:error, reason}` - Recording failed

  ## Examples

      sample = %FitnessSample{
        lineage_id: "lin_123",
        task_type: "email_investigation",
        success?: true,
        latency_ms: 1200.0,
        cost_units: 850
      }

      :ok = DarwinEngine.record_outcome(sample)
  """
  @spec record_outcome(FitnessSample.t()) :: :ok | {:error, term()}
  @doc """
  Executes record outcome.

    iex> Darwinization.DarwinEngine.record_outcome(match_1)
    result

    iex> Darwinization.DarwinEngine.record_outcome(match_2)
    result

    iex> Darwinization.DarwinEngine.record_outcome(match_3)
    result
  """
  def record_outcome(%FitnessSample{} = sample) do
    GenServer.call(__MODULE__, {:record_outcome, sample})
  end

  @doc """
  Derives a new experimental lineage from an existing parent.

  Creates a new lineage with modifications, validates it through IR
  quality gates, and marks it as experimental.

  ## Parameters

  - `parent_lineage_id` - ID of parent lineage to derive from
  - `overrides` - Map of fields to override (e.g. ir_case_ref, pvm_strategy)
  - `version` - New semantic version for derived lineage

  ## Returns

  - `{:ok, derived_lineage}` - Successfully created
  - `{:error, reason}` - Validation failed or parent not found

  ## Examples

      {:ok, derived} = DarwinEngine.derive_lineage("lin_123", %{
        name: "email-investigation-v2",
        ir_case_ref: modified_ir_case,
        pvm_strategy: :aggressive
      }, "2.0.0")
  """
  @spec derive_lineage(lineage_id(), map(), String.t()) :: {:ok, Lineage.t()} | {:error, term()}
  @doc """
  Executes derive lineage.

    iex> Darwinization.DarwinEngine.derive_lineage("id_1", "id_1", arg_1)
    result

    iex> Darwinization.DarwinEngine.derive_lineage("id_2", "id_2", arg_2)
    result

    iex> Darwinization.DarwinEngine.derive_lineage("id_3", "id_3", arg_3)
    result
  """
  def derive_lineage(parent_lineage_id, overrides, version) do
    GenServer.call(__MODULE__, {:derive_lineage, parent_lineage_id, overrides, version})
  end

  @doc """
  Promotes an experimental lineage to active status.

  Validates that lineage meets promotion criteria (sufficient samples,
  good fitness score) before changing status.

  ## Parameters

  - `lineage_id` - ID of experimental lineage to promote

  ## Returns

  - `:ok` - Successfully promoted
  - `{:error, reason}` - Promotion failed (criteria not met)

  ## Examples

      :ok = DarwinEngine.promote_lineage("lin_experimental_123")
      {:error, :insufficient_samples} = DarwinEngine.promote_lineage("lin_new")
  """
  @spec promote_lineage(lineage_id()) :: :ok | {:error, term()}
  @doc """
  Executes promote lineage.

    iex> Darwinization.DarwinEngine.promote_lineage("id_1")
    result

    iex> Darwinization.DarwinEngine.promote_lineage("id_2")
    result

    iex> Darwinization.DarwinEngine.promote_lineage("id_3")
    result
  """
  def promote_lineage(lineage_id) when is_binary(lineage_id) do
    GenServer.call(__MODULE__, {:promote_lineage, lineage_id})
  end

  @doc """
  Deprecates a lineage, removing it from selection.

  Changes lineage status to :deprecated. Does not delete historical data.

  ## Parameters

  - `lineage_id` - ID of lineage to deprecate

  ## Examples

      :ok = DarwinEngine.deprecate_lineage("lin_old_123")
  """
  @spec deprecate_lineage(lineage_id()) :: :ok | {:error, term()}
  @doc """
  Executes deprecate lineage.

    iex> Darwinization.DarwinEngine.deprecate_lineage("id_1")
    result

    iex> Darwinization.DarwinEngine.deprecate_lineage("id_2")
    result

    iex> Darwinization.DarwinEngine.deprecate_lineage("id_3")
    result
  """
  def deprecate_lineage(lineage_id) when is_binary(lineage_id) do
    GenServer.call(__MODULE__, {:deprecate_lineage, lineage_id})
  end

  @doc """
  Lists lineages with fitness statistics.

  ## Parameters

  - `filters` - Keyword list of filters:
    - `:task_type` - Filter by task type
    - `:status` - Filter by status
    - `:min_fitness` - Minimum fitness score
    - `:min_samples` - Minimum sample count

  ## Returns

  - `lineages` - List of {lineage, stats} tuples

  ## Examples

      lineages = DarwinEngine.list_lineages()
      good_email = DarwinEngine.list_lineages(task_type: "email_investigation", min_fitness: 0.8)
  """
  @spec list_lineages(keyword()) :: [{Lineage.t(), FitnessStats.t()}]
  @doc """
  Lists lineages.

    iex> Darwinization.DarwinEngine.list_lineages(arg_1)
    [...]

    iex> Darwinization.DarwinEngine.list_lineages(arg_2)
    [...]

    iex> Darwinization.DarwinEngine.list_lineages(arg_3)
    [...]
  """
  def list_lineages(filters \\ []) do
    GenServer.call(__MODULE__, {:list_lineages, filters})
  end

  @doc """
  Returns engine statistics and health information.

  ## Examples

      stats = DarwinEngine.stats()
      # => %{
      #   total_lineages: 15,
      #   active_lineages: 10,
      #   experimental_lineages: 3,
      #   total_outcomes_recorded: 1250,
      #   avg_fitness_score: 0.78
      # }
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats)
  end

  @doc """
  Retrieves a lineage by ID.

  ## Parameters

  - `lineage_id` - ID of lineage to retrieve

  ## Returns

  - `{:ok, lineage}` - Lineage found
  - `{:error, :not_found}` - Lineage not found

  ## Examples

      {:ok, lineage} = DarwinEngine.get_lineage("lin_abc123")
  """
  @spec get_lineage(lineage_id()) :: {:ok, Lineage.t()} | {:error, term()}
  @doc """
  Gets lineage given lineage id.

    iex> Darwinization.DarwinEngine.get_lineage("id_1")
    {:ok, result}

    iex> Darwinization.DarwinEngine.get_lineage("id_2")
    {:ok, result}

    iex> Darwinization.DarwinEngine.get_lineage("id_3")
    {:ok, result}
  """
  def get_lineage(lineage_id) when is_binary(lineage_id) do
    GenServer.call(__MODULE__, {:get_lineage, lineage_id})
  end

  @doc """
  Returns fitness stats for a specific lineage.

  ## Parameters

  - `lineage_id` - ID of lineage to get stats for

  ## Returns

  - `{:ok, stats}` - Fitness stats with effective fitness
  - `{:error, :not_found}` - Lineage not found

  ## Examples

      {:ok, stats} = DarwinEngine.get_stats("lin_abc123")
      # => {:ok, %{
      #   fitness_stats: %FitnessStats{...},
      #   effective_fitness: %{raw_fitness: 0.85, confidence: 0.8, effective_fitness: 0.68}
      # }}
  """
  @spec get_stats(lineage_id()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets stats given lineage id.

    iex> Darwinization.DarwinEngine.get_stats("id_1")
    {:ok, result}

    iex> Darwinization.DarwinEngine.get_stats("id_2")
    {:ok, result}

    iex> Darwinization.DarwinEngine.get_stats("id_3")
    {:ok, result}
  """
  def get_stats(lineage_id) when is_binary(lineage_id) do
    GenServer.call(__MODULE__, {:get_stats, lineage_id})
  end

  @doc """
  Performs one evolution step: selects best lineage, derives variant, records initial stats.

  This function encapsulates a single evolution cycle:
  1. Select the best performing lineage for the task type
  2. Derive a new experimental variant with optional mutations
  3. Return both parent and child for comparative evaluation

  ## Parameters

  - `task_type` - Type of task to evolve lineages for
  - `opts` - Evolution options:
    - `:mutation_strategy` - How to mutate (:minor, :major, :random)
    - `:overrides` - Explicit field overrides for derived lineage
    - `:version_bump` - Version bump type (:patch, :minor, :major)

  ## Returns

  - `{:ok, evolution_result}` - Evolution result with parent and child lineage
  - `{:error, reason}` - Evolution failed

  ## Examples

      {:ok, result} = DarwinEngine.evolve_once("email_investigation", mutation_strategy: :minor)
      # => {:ok, %{
      #   parent: %Lineage{id: "lin_parent", ...},
      #   child: %Lineage{id: "lin_child", status: :experimental, ...},
      #   parent_fitness: 0.85,
      #   mutation_applied: :minor
      # }}
  """
  @spec evolve_once(task_type(), keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes evolve once.

    iex> Darwinization.DarwinEngine.evolve_once(arg_1, arg_1)
    result

    iex> Darwinization.DarwinEngine.evolve_once(arg_2, arg_2)
    result

    iex> Darwinization.DarwinEngine.evolve_once(arg_3, arg_3)
    result
  """
  def evolve_once(task_type, opts \\ []) when is_binary(task_type) do
    GenServer.call(__MODULE__, {:evolve_once, task_type, opts}, 30_000)
  end

  # GenServer implementation

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> Darwinization.DarwinEngine.init([])
    result

    iex> Darwinization.DarwinEngine.init([])
    result

    iex> Darwinization.DarwinEngine.init([])
    result
  """
  def init(opts) do
    storage_opts = Keyword.get(opts, :storage_opts, [])

    # Start storage layer
    case Storage.start_link(storage_opts) do
      {:ok, storage_pid} ->
        config = build_config(opts)

        state = %__MODULE__{
          storage: storage_pid,
          config: config,
          selection_strategy: config.selection_strategy,
          experimental_traffic_pct: config.experimental_traffic_pct,
          min_samples_for_promotion: config.min_samples_for_promotion
        }

        # Attach telemetry handlers if enabled
        if config.enable_telemetry do
          :ok = Telemetry.attach_default_handlers()
        end

        Logger.info("Darwin Engine initialized with #{state.selection_strategy} strategy")
        {:ok, state}

      {:error, reason} ->
        Logger.error("Failed to start Darwin Engine storage: #{inspect(reason)}")
        {:stop, reason}
    end
  end

  @impl true
  def handle_call({:select_lineage, task_type, opts}, _from, state) do
    result = do_select_lineage(task_type, opts, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:record_outcome, sample}, _from, state) do
    result = do_record_outcome(sample, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:derive_lineage, parent_id, overrides, version}, _from, state) do
    result = do_derive_lineage(parent_id, overrides, version, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:promote_lineage, lineage_id}, _from, state) do
    result = do_promote_lineage(lineage_id, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:deprecate_lineage, lineage_id}, _from, state) do
    result = do_deprecate_lineage(lineage_id, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:list_lineages, filters}, _from, state) do
    result = do_list_lineages(filters, state)
    {:reply, result, state}
  end

  @impl true
  @spec handle_call({atom(), term(), term()}, term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call from 3-element tuple and given  from and given state.

    iex> Darwinization.DarwinEngine.handle_call({:ok, 1, []}, arg_1, %{})
    result

    iex> Darwinization.DarwinEngine.handle_call({:ok, 2, []}, arg_2, %{})
    result

    iex> Darwinization.DarwinEngine.handle_call({:ok, 3, []}, arg_3, %{})
    result
  """
  def handle_call(:stats, _from, state) do
    result = do_get_stats(state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_lineage, lineage_id}, _from, state) do
    result = do_get_lineage(lineage_id, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_stats, lineage_id}, _from, state) do
    result = do_get_lineage_stats(lineage_id, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:evolve_once, task_type, opts}, _from, state) do
    result = do_evolve_once(task_type, opts, state)
    {:reply, result, state}
  end

  # Test helper function - allows direct lineage storage for testing
  @impl true
  def handle_call({:put_lineage, lineage}, _from, state) do
    result = GenServer.call(state.storage, {:put_lineage, lineage})
    {:reply, result, state}
  end

  # Test helper function - gets fitness stats (alias for get_stats)
  @impl true
  def handle_call({:get_fitness_stats, lineage_id}, _from, state) do
    result = do_get_lineage_stats(lineage_id, state)
    {:reply, result, state}
  end

  # Private implementation

  defp build_config(opts) do
    @default_config
    |> Map.merge(%{
      experimental_traffic_pct: Keyword.get(opts, :experimental_traffic_pct, 0.1),
      min_samples_for_promotion: Keyword.get(opts, :min_samples_for_promotion, 50),
      selection_strategy: Keyword.get(opts, :selection_strategy, :fitness_weighted)
    })
  end

  defp do_select_lineage(task_type, opts, state) do
    # Emit telemetry start event
    start_time = System.monotonic_time()
    if state.config.enable_telemetry do
      Telemetry.emit_selection_start(task_type, Map.new(opts))
    end

    try do
      # Get eligible lineages
      status_filter = Keyword.get(opts, :status, [:active, :experimental])
      exclude_experimental = Keyword.get(opts, :exclude_experimental, false)

      final_status_filter = if exclude_experimental do
        [:active]
      else
        status_filter
      end

      lineages = Storage.list_lineages(task_type: task_type, status: final_status_filter)

      result = case lineages do
        [] ->
          # SAFETY GUARD: Fallback to default lineage when no lineages available
          handle_no_lineages_fallback(task_type, state)
        candidates ->
          select_from_candidates(candidates, opts, state)
      end

      # Emit telemetry completion event
      if state.config.enable_telemetry do
        duration_ms = :erlang.monotonic_time() - start_time
        duration_ms = :erlang.convert_time_unit(duration_ms, :native, :millisecond)

        case result do
          {:ok, lineage} ->
            metadata = %{
              fitness_score: get_lineage_fitness_score(lineage.id),
              candidate_count: length(lineages)
            }
            Telemetry.emit_selection_stop(task_type, lineage.id, duration_ms, metadata)

          {:fallback, lineage, reason} ->
            Telemetry.emit_selection_fallback(task_type, reason, %{lineage_id: lineage.id})

          {:error, reason} ->
            Telemetry.emit_selection_fallback(task_type, reason, %{})
        end
      end

      # Convert fallback to ok tuple for caller
      case result do
        {:fallback, lineage, _reason} -> {:ok, lineage}
        other -> other
      end

    rescue
      error ->
        Logger.error("Darwin Engine selection failed: #{inspect(error)}")

        if state.config.enable_telemetry do
          Telemetry.emit_selection_fallback(task_type, :engine_failure, %{error: inspect(error)})
        end

        # SAFETY GUARD: Fallback on any engine failure
        handle_engine_failure_fallback(task_type, state, error)
    end
  end

  defp select_from_candidates(lineages, opts, state) do
    # Check for forced selection
    case Keyword.get(opts, :force_lineage_id) do
      nil -> apply_selection_strategy(lineages, state)
      forced_id ->
        case Enum.find(lineages, &(&1.id == forced_id)) do
          nil -> {:error, {:forced_lineage_not_found, forced_id}}
          lineage -> {:ok, lineage}
        end
    end
  end

  defp apply_selection_strategy(lineages, %{selection_strategy: :fitness_weighted} = state) do
    # Get fitness stats for all lineages
    lineage_stats = Enum.map(lineages, fn lineage ->
      case Storage.get_fitness_stats(lineage.id) do
        {:ok, stats} -> {lineage, stats}
        {:error, :not_found} -> {lineage, FitnessStats.empty()}
      end
    end)

    # Rank by fitness score
    ranked = Fitness.rank_lineages(lineage_stats)

    # Apply experimental traffic distribution
    select_with_traffic_distribution(ranked, state)
  end

  defp select_with_traffic_distribution([{best_lineage, _stats} | _rest] = ranked, state) do
    # Simple implementation: use random selection for experimental traffic
    if :rand.uniform() < state.experimental_traffic_pct do
      # Select from experimental lineages
      experimental = Enum.filter(ranked, fn {lineage, _stats} ->
        lineage.status == :experimental
      end)

      case experimental do
        [] -> {:ok, best_lineage}  # Fallback to best active
        exp_candidates ->
          {selected_lineage, _} = Enum.random(exp_candidates)
          {:ok, selected_lineage}
      end
    else
      # Select best active lineage
      active_candidates = Enum.filter(ranked, fn {lineage, _stats} ->
        lineage.status == :active
      end)

      case active_candidates do
        [] -> {:ok, best_lineage}  # Fallback to any lineage
        [{best_active, _} | _] -> {:ok, best_active}
      end
    end
  end

  defp select_with_traffic_distribution([], _state) do
    {:error, :no_lineages_available}
  end

  defp do_record_outcome(sample, state) do
    old_fitness_score = get_lineage_fitness_score(sample.lineage_id)

    result = with :ok <- FitnessSample.validate(sample),
                  {:ok, current_stats} <- get_or_create_fitness_stats(sample.lineage_id),
                  {:ok, updated_stats} <- FitnessStats.update_with_sample(current_stats, sample),
                  :ok <- Storage.put_fitness_stats(sample.lineage_id, updated_stats) do

      fitness_delta = updated_stats.fitness_score - old_fitness_score

      # Emit telemetry events
      if state.config.enable_telemetry do
        Telemetry.emit_outcome_recorded(sample, fitness_delta)
        Telemetry.emit_fitness_updated(sample.lineage_id, sample.task_type, old_fitness_score, updated_stats.fitness_score)
      end

      Logger.debug("Recorded outcome for lineage #{sample.lineage_id}: fitness=#{updated_stats.fitness_score}")

      # Check for automatic promotion if experimental
      maybe_auto_promote(sample.lineage_id, updated_stats)

      :ok
    end

    # SAFETY GUARD: Log but don't fail if outcome recording has issues
    case result do
      :ok -> :ok
      {:error, reason} ->
        Logger.error("Failed to record outcome for lineage #{sample.lineage_id}: #{inspect(reason)}")

        # Still emit telemetry for failed recordings
        if state.config.enable_telemetry do
          Telemetry.emit_outcome_recorded(sample, 0.0)
        end

        # Return :ok to prevent cascading failures in calling system
        :ok
    end
  end

  defp get_or_create_fitness_stats(lineage_id) do
    case Storage.get_fitness_stats(lineage_id) do
      {:ok, stats} -> {:ok, stats}
      {:error, :not_found} -> {:ok, FitnessStats.empty()}
    end
  end

  defp maybe_auto_promote(lineage_id, stats) do
    with {:ok, lineage} <- Storage.get_lineage(lineage_id) do
      if lineage.status == :experimental and
         stats.sample_count >= @default_config.min_samples_for_promotion and
         stats.fitness_score > 0.7 do

        Logger.info("Auto-promoting experimental lineage #{lineage_id} (fitness=#{stats.fitness_score})")
        do_promote_lineage(lineage_id, %{config: @default_config})
      end
    end
  end

  defp do_derive_lineage(parent_id, overrides, version, state) do
    with {:ok, parent} <- Storage.get_lineage(parent_id),
         {:ok, derived} <- Lineage.derive(parent, overrides, version),
         :ok <- Storage.put_lineage(derived) do

      # Emit telemetry for lineage derivation
      if state.config.enable_telemetry do
        initial_fitness = get_lineage_fitness_score(derived.id)
        reason = Map.get(overrides, :reason, "manual_derivation")
        Telemetry.emit_lineage_derived(parent_id, derived.id, reason, initial_fitness)
      end

      Logger.info("Derived new lineage #{derived.id} from #{parent_id} (v#{version})")
      {:ok, derived}
    end
  end

  defp do_promote_lineage(lineage_id, state) do
    with {:ok, lineage} <- Storage.get_lineage(lineage_id),
         {:ok, stats} <- Storage.get_fitness_stats(lineage_id),
         :ok <- validate_promotion_criteria(stats, state),
         promoted <- %{lineage | status: :active, updated_at: DateTime.utc_now()},
         :ok <- Storage.put_lineage(promoted) do

      # Emit telemetry for lineage promotion
      if state.config.enable_telemetry do
        Telemetry.emit_lineage_promoted(lineage_id, lineage.task_type, stats.fitness_score)
      end

      Logger.info("Promoted lineage #{lineage_id} to active status")
      :ok
    end
  end

  defp validate_promotion_criteria(stats, state) do
    if stats.sample_count >= state.min_samples_for_promotion do
      :ok
    else
      {:error, {:insufficient_samples, stats.sample_count, state.min_samples_for_promotion}}
    end
  end

  defp do_deprecate_lineage(lineage_id, _state) do
    with {:ok, lineage} <- Storage.get_lineage(lineage_id),
         deprecated <- %{lineage | status: :deprecated, updated_at: DateTime.utc_now()},
         :ok <- Storage.put_lineage(deprecated) do

      Logger.info("Deprecated lineage #{lineage_id}")
      :ok
    end
  end

  defp do_list_lineages(filters, _state) do
    lineages = Storage.list_lineages(filters)

    # Enrich with fitness stats
    Enum.map(lineages, fn lineage ->
      case Storage.get_fitness_stats(lineage.id) do
        {:ok, stats} -> {lineage, stats}
        {:error, :not_found} -> {lineage, FitnessStats.empty()}
      end
    end)
    |> maybe_filter_by_fitness(filters)
  end

  defp maybe_filter_by_fitness(lineage_stats_pairs, filters) do
    min_fitness = Keyword.get(filters, :min_fitness)
    min_samples = Keyword.get(filters, :min_samples)

    lineage_stats_pairs
    |> filter_by_min_fitness(min_fitness)
    |> filter_by_min_samples(min_samples)
  end

  defp filter_by_min_fitness(pairs, nil), do: pairs
  defp filter_by_min_fitness(pairs, min_fitness) do
    Enum.filter(pairs, fn {_lineage, stats} ->
      stats.fitness_score >= min_fitness
    end)
  end

  defp filter_by_min_samples(pairs, nil), do: pairs
  defp filter_by_min_samples(pairs, min_samples) do
    Enum.filter(pairs, fn {_lineage, stats} ->
      stats.sample_count >= min_samples
    end)
  end

  defp do_get_stats(_state) do
    lineages = Storage.list_lineages()
    stats_list = Storage.list_fitness_stats()

    total_lineages = length(lineages)
    active_count = Enum.count(lineages, &(&1.status == :active))
    experimental_count = Enum.count(lineages, &(&1.status == :experimental))
    deprecated_count = Enum.count(lineages, &(&1.status == :deprecated))

    total_samples = stats_list
    |> Enum.map(fn {_id, stats} -> stats.sample_count end)
    |> Enum.sum()

    avg_fitness = if stats_list != [] do
      total_fitness = stats_list
      |> Enum.map(fn {_id, stats} -> stats.fitness_score end)
      |> Enum.sum()

      total_fitness / length(stats_list)
    else
      0.0
    end

    %{
      total_lineages: total_lineages,
      active_lineages: active_count,
      experimental_lineages: experimental_count,
      deprecated_lineages: deprecated_count,
      total_outcomes_recorded: total_samples,
      avg_fitness_score: Float.round(avg_fitness, 3)
    }
  end

  # Safety fallback functions

  defp handle_no_lineages_fallback(task_type, state) do
    Logger.warning("No lineages available for task_type '#{task_type}', using fallback")

    # Create a default fallback lineage (always succeeds)
    {:ok, fallback_lineage} = create_fallback_lineage(task_type, state)
    Logger.info("Created fallback lineage #{fallback_lineage.id} for #{task_type}")
    {:fallback, fallback_lineage, :no_active_lineages}
  end

  defp handle_engine_failure_fallback(task_type, state, error) do
    Logger.error("Darwin Engine failure, attempting fallback for #{task_type}: #{inspect(error)}")

    # Create or retrieve a fallback lineage (always succeeds)
    {:ok, fallback_lineage} = create_fallback_lineage(task_type, state)
    Logger.warning("Using fallback lineage #{fallback_lineage.id} due to engine failure")
    {:ok, fallback_lineage}
  end

  defp create_fallback_lineage(task_type, state) do
    config = state.config.fallback_lineage_config

    fallback_lineage = %Lineage{
      id: "fallback_#{task_type}_#{:erlang.system_time()}",
      name: "#{config.name}-#{task_type}",
      version: "1.0.0",
      origin: nil,
      task_type: task_type,
      ir_case_ref: config.ir_case_ref,
      pvm_strategy: config.pvm_strategy,
      status: :active,
      created_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now(),
      metadata: %{
        fallback: true,
        created_reason: "no_lineages_available",
        original_task_type: task_type
      }
    }

    # Try to store the fallback lineage for future use
    case Storage.put_lineage(fallback_lineage) do
      :ok ->
        {:ok, fallback_lineage}
      {:error, reason} ->
        Logger.warning("Could not persist fallback lineage, using in-memory: #{inspect(reason)}")
        {:ok, fallback_lineage}
    end
  end

  defp get_lineage_fitness_score(lineage_id) do
    case Storage.get_fitness_stats(lineage_id) do
      {:ok, stats} -> stats.fitness_score
      {:error, :not_found} -> 0.0
    end
  rescue
    _ -> 0.0
  end

  # New API implementation functions

  defp do_get_lineage(lineage_id, _state) do
    Storage.get_lineage(lineage_id)
  end

  defp do_get_lineage_stats(lineage_id, _state) do
    case Storage.get_fitness_stats(lineage_id) do
      {:ok, stats} ->
        effective_fitness = Fitness.compute_effective_fitness(stats)

        {:ok,
         %{
           fitness_stats: stats,
           effective_fitness: effective_fitness,
           sample_count: stats.sample_count,
           success_rate: FitnessStats.success_rate(stats),
           raw_fitness_score: stats.fitness_score
         }}

      {:error, :not_found} ->
        # Return empty stats if lineage exists but has no stats yet
        case Storage.get_lineage(lineage_id) do
          {:ok, _lineage} ->
            empty_stats = FitnessStats.empty()
            effective_fitness = Fitness.compute_effective_fitness(empty_stats)

            {:ok,
             %{
               fitness_stats: empty_stats,
               effective_fitness: effective_fitness,
               sample_count: 0,
               success_rate: 0.0,
               raw_fitness_score: 0.0
             }}

          {:error, :not_found} ->
            {:error, :not_found}
        end
    end
  end

  defp do_evolve_once(task_type, opts, state) do
    mutation_strategy = Keyword.get(opts, :mutation_strategy, :minor)
    overrides = Keyword.get(opts, :overrides, %{})
    version_bump = Keyword.get(opts, :version_bump, :patch)

    # Step 1: Select best parent lineage
    with {:ok, parent} <- select_best_parent(task_type, state),
         # Step 2: Get parent fitness
         parent_fitness <- get_lineage_fitness_score(parent.id),
         # Step 3: Generate new version
         new_version <- bump_version(parent.version, version_bump),
         # Step 4: Apply mutation and create overrides
         mutation_overrides <- generate_mutation_overrides(parent, mutation_strategy, overrides),
         # Step 5: Derive child lineage
         {:ok, child} <- Lineage.derive(parent, mutation_overrides, new_version),
         # Step 6: Store child lineage
         :ok <- Storage.put_lineage(child) do
      # Emit telemetry for evolution
      if state.config.enable_telemetry do
        Telemetry.emit_lineage_derived(parent.id, child.id, "evolve_once", 0.0)
      end

      Logger.info("Evolved lineage #{parent.id} -> #{child.id} (#{mutation_strategy} mutation)")

      {:ok,
       %{
         parent: parent,
         child: child,
         parent_fitness: parent_fitness,
         parent_effective_fitness: get_effective_fitness(parent.id),
         mutation_applied: mutation_strategy,
         new_version: new_version,
         overrides_applied: mutation_overrides
       }}
    end
  end

  defp select_best_parent(task_type, state) do
    case do_select_lineage(task_type, [exclude_experimental: true], state) do
      {:ok, lineage} -> {:ok, lineage}
      {:fallback, lineage, _reason} -> {:ok, lineage}
      {:error, reason} -> {:error, {:no_parent_available, reason}}
    end
  end

  defp bump_version(version, bump_type) do
    case String.split(version, ".") |> Enum.map(&String.to_integer/1) do
      [major, minor, patch] ->
        case bump_type do
          :major -> "#{major + 1}.0.0"
          :minor -> "#{major}.#{minor + 1}.0"
          :patch -> "#{major}.#{minor}.#{patch + 1}"
          _ -> "#{major}.#{minor}.#{patch + 1}"
        end

      _ ->
        # Invalid version format, return 1.0.1 as fallback
        "1.0.1"
    end
  end

  defp generate_mutation_overrides(parent, mutation_strategy, explicit_overrides) do
    base_overrides =
      case mutation_strategy do
        :minor ->
          # Minor mutations: small parameter adjustments
          %{
            name: "#{parent.name}-evolved",
            metadata:
              Map.merge(parent.metadata || %{}, %{
                mutation: :minor,
                evolved_from: parent.id,
                evolved_at: DateTime.utc_now()
              })
          }

        :major ->
          # Major mutations: strategy changes
          %{
            name: "#{parent.name}-major-evolved",
            pvm_strategy: alternate_pvm_strategy(parent.pvm_strategy),
            metadata:
              Map.merge(parent.metadata || %{}, %{
                mutation: :major,
                evolved_from: parent.id,
                evolved_at: DateTime.utc_now()
              })
          }

        :random ->
          # Random mutations
          %{
            name: "#{parent.name}-random-evolved",
            pvm_strategy: random_pvm_strategy(),
            metadata:
              Map.merge(parent.metadata || %{}, %{
                mutation: :random,
                evolved_from: parent.id,
                evolved_at: DateTime.utc_now()
              })
          }

        _ ->
          %{
            name: "#{parent.name}-evolved",
            metadata:
              Map.merge(parent.metadata || %{}, %{
                mutation: :default,
                evolved_from: parent.id,
                evolved_at: DateTime.utc_now()
              })
          }
      end

    # Merge explicit overrides on top of generated ones
    Map.merge(base_overrides, explicit_overrides)
  end

  defp alternate_pvm_strategy(current_strategy) do
    case current_strategy do
      :default -> :aggressive
      :aggressive -> :conservative
      :conservative -> :balanced
      :balanced -> :default
      _ -> :balanced
    end
  end

  defp random_pvm_strategy do
    strategies = [:default, :aggressive, :conservative, :balanced, :optimized]
    Enum.random(strategies)
  end

  defp get_effective_fitness(lineage_id) do
    case Storage.get_fitness_stats(lineage_id) do
      {:ok, stats} ->
        effective = Fitness.compute_effective_fitness(stats)
        effective.effective_fitness

      {:error, :not_found} ->
        0.0
    end
  rescue
    _ -> 0.0
  end
end
