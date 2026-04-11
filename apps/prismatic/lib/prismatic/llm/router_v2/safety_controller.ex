defmodule Prismatic.LLM.RouterV2.SafetyController do
  @moduledoc """
  Safety mechanisms for genetic optimization.

  The SafetyController monitors the genetic optimization process and ensures
  safe operation through:

  1. **Parameter Boundary Enforcement** - Validates all parameters within bounds
  2. **Fitness Degradation Detection** - Alerts on performance regression
  3. **Emergency Rollback Triggers** - Automatic rollback on critical degradation
  4. **Rate Limiting** - Prevents excessive evolution cycles

  ## Safety Thresholds

  - **Alert Threshold**: 15% fitness degradation triggers warning
  - **Rollback Threshold**: 25% fitness degradation triggers automatic rollback
  - **Min Evolution Interval**: Maximum 1 evolution cycle per minute
  - **Max Consecutive Mutations**: Pause after 5 mutations without improvement

  ## Safety Modes

  - `:normal` - Full genetic optimization enabled
  - `:cautious` - Reduced mutation rates, increased monitoring
  - `:locked` - Genetic optimization disabled, manual unlock required

  ## Usage

      # Check if evolution is allowed
      if SafetyController.can_evolve?() do
        perform_evolution()
      end

      # Record evolution result
      case SafetyController.record_evolution(old_fitness, new_fitness) do
        :ok -> continue()
        :rollback_required -> trigger_rollback()
      end

      # Validate genome parameters
      case SafetyController.validate_genome(genome) do
        :ok -> apply_genome(genome)
        {:error, violations} -> handle_violations(violations)
      end

      # Emergency rollback
      SafetyController.emergency_rollback("performance degradation detected")
  """

  use GenServer
  require Logger

  alias Prismatic.LLM.RouterV2.{Crossover, Genome}
  alias PrismaticBlackboard.MCP.Client, as: MCPClient

  @default_config %{
    fitness_degradation_alert_threshold: 0.15,
    fitness_degradation_rollback_threshold: 0.25,
    min_evolution_interval_ms: 60_000,
    max_consecutive_mutations: 5,
    lock_duration_after_rollback_ms: 1_800_000,
    enable_auto_rollback: true
  }

  @type safety_mode :: :normal | :cautious | :locked

  defstruct [
    :baseline_fitness,
    :last_evolution,
    :consecutive_mutations,
    :safety_mode,
    :lock_until,
    :config,
    :rollback_count
  ]

  @type t :: %__MODULE__{
          baseline_fitness: float() | nil,
          last_evolution: DateTime.t() | nil,
          consecutive_mutations: non_neg_integer(),
          safety_mode: safety_mode(),
          lock_until: DateTime.t() | nil,
          config: map(),
          rollback_count: non_neg_integer()
        }

  ## Public API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Check if evolution is currently allowed.

  Returns `false` if:
  - Safety mode is `:locked`
  - Not enough time since last evolution
  - Too many consecutive mutations without improvement
  """
  @spec can_evolve?() :: boolean()
  def can_evolve? do
    GenServer.call(__MODULE__, :can_evolve?, 15_000)
  end

  @doc """
  Record evolution result and check for safety violations.

  ## Parameters
  - `old_fitness` - Fitness before evolution
  - `new_fitness` - Fitness after evolution

  ## Returns
  - `:ok` - Evolution recorded, no issues
  - `:rollback_required` - Critical degradation, rollback needed
  """
  @spec record_evolution(float(), float()) :: :ok | :rollback_required
  def record_evolution(old_fitness, new_fitness) do
    GenServer.call(__MODULE__, {:record_evolution, old_fitness, new_fitness}, 15_000)
  end

  @doc """
  Validate genome parameters are within bounds.

  ## Returns
  - `:ok` - All parameters within bounds
  - `{:error, violations}` - List of violated parameter names
  """
  @spec validate_genome(Genome.t()) :: :ok | {:error, [atom()]}
  def validate_genome(%Genome{} = genome) do
    violations =
      genome.genes
      |> Enum.filter(fn {_name, gene} ->
        {min_val, max_val} = gene.bounds
        gene.value < min_val or gene.value > max_val
      end)
      |> Enum.map(fn {name, _gene} -> name end)

    if Enum.empty?(violations) do
      :ok
    else
      {:error, violations}
    end
  end

  @doc """
  Force emergency rollback to baseline genome.

  ## Parameters
  - `reason` - Human-readable reason for rollback
  """
  @spec emergency_rollback(String.t()) :: :ok | {:error, term()}
  def emergency_rollback(reason) do
    GenServer.call(__MODULE__, {:emergency_rollback, reason}, 15_000)
  end

  @doc """
  Get current safety status.
  """
  @spec get_status() :: map()
  def get_status do
    GenServer.call(__MODULE__, :get_status, 15_000)
  end

  @doc """
  Set baseline fitness for degradation comparison.
  """
  @spec set_baseline(float()) :: :ok
  def set_baseline(fitness) do
    GenServer.cast(__MODULE__, {:set_baseline, fitness})
  end

  @doc """
  Manually unlock after a lock period.
  """
  @spec unlock() :: :ok | {:error, term()}
  def unlock do
    GenServer.call(__MODULE__, :unlock, 15_000)
  end

  @doc """
  Get recommended mutation rate modifier based on safety state.

  Returns a multiplier for mutation rates:
  - `:normal` mode -> 1.0
  - `:cautious` mode -> 0.5
  - `:locked` mode -> 0.0
  """
  @spec get_mutation_rate_modifier() :: float()
  def get_mutation_rate_modifier do
    GenServer.call(__MODULE__, :get_mutation_rate_modifier, 15_000)
  end

  ## GenServer Callbacks

  @impl GenServer
  def init(opts) do
    config =
      @default_config
      |> Map.merge(Application.get_env(:prismatic, __MODULE__, %{}))
      |> Map.merge(Enum.into(opts, %{}))

    state = %__MODULE__{
      baseline_fitness: nil,
      last_evolution: nil,
      consecutive_mutations: 0,
      safety_mode: :normal,
      lock_until: nil,
      config: config,
      rollback_count: 0
    }

    # Try to load baseline from blackboard
    state =
      case MCPClient.retrieve("router:genetic:baseline_fitness") do
        {:ok, %{"fitness" => fitness}} -> %{state | baseline_fitness: fitness}
        _ -> state
      end

    Logger.info("[SafetyController] Initialized in #{state.safety_mode} mode")

    {:ok, state}
  end

  @impl GenServer
  def handle_call(:can_evolve?, _from, state) do
    now = DateTime.utc_now()

    can_evolve =
      cond do
        # Locked mode
        state.safety_mode == :locked ->
          if state.lock_until && DateTime.compare(now, state.lock_until) == :gt do
            # Lock expired, auto-unlock to cautious
            false
          else
            false
          end

        # Check lock_until even in other modes
        state.lock_until && DateTime.compare(now, state.lock_until) == :lt ->
          false

        # Rate limiting
        state.last_evolution &&
            DateTime.diff(now, state.last_evolution, :millisecond) <
              state.config.min_evolution_interval_ms ->
          false

        # Too many consecutive mutations
        state.consecutive_mutations >= state.config.max_consecutive_mutations ->
          false

        true ->
          true
      end

    {:reply, can_evolve, state}
  end

  @impl GenServer
  def handle_call({:record_evolution, old_fitness, new_fitness}, _from, state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    # Update baseline if not set
    baseline = state.baseline_fitness || old_fitness

    # Calculate degradation from baseline
    degradation =
      if baseline > 0 do
        (baseline - new_fitness) / baseline
      else
        0.0
      end

    {result, new_state} =
      cond do
        # Critical degradation - emergency rollback
        degradation >= state.config.fitness_degradation_rollback_threshold ->
          Logger.error(
            "[SafetyController] Emergency rollback triggered: " <>
              "#{Float.round(degradation * 100, 1)}% degradation"
          )

          emit_telemetry(:emergency_rollback, %{
            degradation: degradation,
            baseline: baseline,
            current: new_fitness
          })

          if state.config.enable_auto_rollback do
            perform_auto_rollback(state)
          end

          lock_until = DateTime.add(now, div(state.config.lock_duration_after_rollback_ms, 1000))

          {:rollback_required,
           %{
             state
             | safety_mode: :locked,
               lock_until: lock_until,
               rollback_count: state.rollback_count + 1
           }}

        # Alert threshold - switch to cautious mode
        degradation >= state.config.fitness_degradation_alert_threshold ->
          Logger.warning(
            "[SafetyController] Fitness degradation alert: " <>
              "#{Float.round(degradation * 100, 1)}%"
          )

          emit_telemetry(:degradation_alert, %{
            degradation: degradation,
            baseline: baseline,
            current: new_fitness
          })

          {:ok,
           %{
             state
             | safety_mode: :cautious,
               consecutive_mutations: state.consecutive_mutations + 1,
               last_evolution: now
           }}

        # Improvement - reset counters
        new_fitness > old_fitness ->
          new_baseline = max(baseline, new_fitness)

          # Persist new baseline
          MCPClient.store("router:genetic:baseline_fitness", %{
            "fitness" => new_baseline,
            "timestamp" => DateTime.to_iso8601(now)
          })

          {:ok,
           %{
             state
             | baseline_fitness: new_baseline,
               consecutive_mutations: 0,
               last_evolution: now,
               safety_mode: :normal
           }}

        # No improvement but not degraded
        true ->
          {:ok,
           %{state | consecutive_mutations: state.consecutive_mutations + 1, last_evolution: now}}
      end

    {:reply, result, new_state}
  end

  @impl GenServer
  def handle_call({:emergency_rollback, reason}, _from, state) do
    Logger.error("[SafetyController] Manual emergency rollback: #{reason}")

    perform_auto_rollback(state)

    now = DateTime.utc_now() |> DateTime.truncate(:second)
    lock_until = DateTime.add(now, div(state.config.lock_duration_after_rollback_ms, 1000))

    emit_telemetry(:manual_rollback, %{reason: reason})

    new_state = %{
      state
      | safety_mode: :locked,
        lock_until: lock_until,
        rollback_count: state.rollback_count + 1
    }

    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call(:get_status, _from, state) do
    status = %{
      safety_mode: state.safety_mode,
      baseline_fitness: state.baseline_fitness,
      consecutive_mutations: state.consecutive_mutations,
      last_evolution: state.last_evolution,
      lock_until: state.lock_until,
      rollback_count: state.rollback_count,
      can_evolve: calculate_can_evolve(state)
    }

    {:reply, status, state}
  end

  @impl GenServer
  def handle_call(:unlock, _from, %{safety_mode: :locked} = state) do
    Logger.info("[SafetyController] Manual unlock")

    new_state = %{state | safety_mode: :cautious, lock_until: nil, consecutive_mutations: 0}

    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call(:unlock, _from, state) do
    {:reply, {:error, :not_locked}, state}
  end

  @impl GenServer
  def handle_call(:get_mutation_rate_modifier, _from, state) do
    modifier =
      case state.safety_mode do
        :normal -> 1.0
        :cautious -> 0.5
        :locked -> 0.0
      end

    {:reply, modifier, state}
  end

  @impl GenServer
  def handle_cast({:set_baseline, fitness}, state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    # Persist baseline
    MCPClient.store("router:genetic:baseline_fitness", %{
      "fitness" => fitness,
      "timestamp" => DateTime.to_iso8601(now)
    })

    {:noreply, %{state | baseline_fitness: fitness}}
  end

  ## Private Functions

  defp calculate_can_evolve(state) do
    now = DateTime.utc_now()

    cond do
      state.safety_mode == :locked -> false
      state.lock_until && DateTime.compare(now, state.lock_until) == :lt -> false
      state.consecutive_mutations >= state.config.max_consecutive_mutations -> false
      true -> true
    end
  end

  defp perform_auto_rollback(state) do
    # Load baseline genome from blackboard
    case MCPClient.retrieve("router:genetic:baseline_genome") do
      {:ok, genome_data} ->
        # Apply baseline to production
        MCPClient.store("router:genetic:production_genome", genome_data)

        Logger.info("[SafetyController] Restored baseline genome")

        emit_telemetry(:baseline_restored, %{})

      {:error, :not_found} ->
        # No baseline - load default
        default_genome = Genome.default()

        MCPClient.store(
          "router:genetic:production_genome",
          Crossover.encode_genome(default_genome)
        )

        Logger.warning("[SafetyController] No baseline available, using default genome")

      {:error, reason} ->
        Logger.error("[SafetyController] Failed to restore baseline: #{inspect(reason)}")
    end

    # Clear any running A/B test
    MCPClient.delete("router:ab_testing:current_experiment")

    # Store current genome as failed variant for analysis
    case MCPClient.retrieve("router:genetic:production_genome") do
      {:ok, current_genome} ->
        MCPClient.store("router:genetic:failed_variant:#{System.system_time(:millisecond)}", %{
          "genome" => current_genome,
          "reason" => "auto_rollback",
          "baseline_fitness" => state.baseline_fitness
        })

      _ ->
        :ok
    end
  end

  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic, :llm, :router_v2, :safety, event],
      %{count: 1},
      metadata
    )
  end
end
