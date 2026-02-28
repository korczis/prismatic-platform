defmodule Prismatic.Safety.SelfHealing.Supervisor do
  @moduledoc """
  Self-Healing Infrastructure Supervisor

  ARCHER SUPREME Self-Healing Infrastructure: Supervises all self-healing
  components with fault-tolerant restart strategies.

  ## Supervised Components

  1. **FailurePatternEngine** - ML-based failure detection and prediction
  2. **HealingStrategyEngine** - Intelligent recovery action selection
  3. **CircuitBreakerRegistry** - System-wide circuit breaker management
  4. **Coordinator** - Main orchestration and health monitoring

  ## Supervision Strategy

  Uses `:one_for_one` because each component can operate independently.
  The Coordinator will detect if sub-components are unavailable and
  operate in degraded mode.

  ## Restart Intensity

  - `max_restarts: 10` - Allow multiple restarts during failures
  - `max_seconds: 60` - Reset restart counter every minute

  ## DOCTRINE

  NO MERCY, NO DOUBTS - Maintain platform resilience at all costs.

  AUTHORITY: ARCHER SUPREME (Cosmic Clearance)
  """

  use Supervisor
  require Logger

  @doc """
  Start the Self-Healing Supervisor.
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl Supervisor
  def init(_opts) do
    Logger.info("[SelfHealing.Supervisor] Initializing self-healing infrastructure...")

    children = [
      # Failure Pattern Engine - Must start first as others may depend on it
      {Prismatic.Safety.SelfHealing.FailurePatternEngine, []},

      # Circuit Breaker Registry - Provides cascade protection
      {Prismatic.Safety.SelfHealing.CircuitBreakerRegistry, []},

      # Healing Strategy Engine - Depends on pattern engine for analysis
      {Prismatic.Safety.SelfHealing.HealingStrategyEngine, []},

      # Coordinator - Main orchestrator, starts last
      {Prismatic.Safety.SelfHealing.Coordinator, []}
    ]

    Logger.info(
      "[SelfHealing.Supervisor] Starting #{length(children)} self-healing components..."
    )

    # Use one_for_one because components can operate independently
    # If one fails, others should continue functioning
    opts = [
      strategy: :one_for_one,
      max_restarts: 10,
      max_seconds: 60
    ]

    Supervisor.init(children, opts)
  end

  @doc """
  Get the status of all supervised children.
  """
  @spec get_children_status() :: [{atom(), :running | :restarting | :not_started}]
  def get_children_status do
    children = Supervisor.which_children(__MODULE__)

    Enum.map(children, fn {id, pid, _type, _modules} ->
      status =
        cond do
          is_pid(pid) and Process.alive?(pid) -> :running
          pid == :restarting -> :restarting
          true -> :not_started
        end

      {id, status}
    end)
  end

  @doc """
  Check if all self-healing components are running.
  """
  @spec all_running?() :: boolean()
  def all_running? do
    get_children_status()
    |> Enum.all?(fn {_id, status} -> status == :running end)
  end

  @doc """
  Get count of running components.
  """
  @spec running_count() :: non_neg_integer()
  def running_count do
    get_children_status()
    |> Enum.count(fn {_id, status} -> status == :running end)
  end
end
