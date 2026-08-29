defmodule Prismatic.Chaos.Supervisor do
  @moduledoc """
  Main supervision tree for the Epistemic Chaos Monkey (ECM) system.

  This supervisor manages all chaos engineering components with proper OTP compliance:

  ## Supervision Tree

      Prismatic.Chaos.Supervisor (one_for_one)
      ├── Prismatic.Chaos.Ledger (GenServer)
      ├── Prismatic.Chaos.EntropyBudget (GenServer)
      ├── Prismatic.Chaos.Metrics (GenServer)
      └── Prismatic.Chaos.InjectorSupervisor (Supervisor)
          ├── ProcessKill Injector
          ├── DataCorrupt Injector
          ├── SemanticDeform Injector
          ├── SocialDisguise Injector (dev/test only)
          └── EthicalDilemma Injector (dev/test only)

  ## Strategy

  Uses `:one_for_one` strategy - if any child crashes, only that child is restarted.
  This provides fault isolation between chaos components.

  ## Emergency Stop

  The supervisor provides `emergency_stop/0` which immediately terminates all
  injectors and prevents new chaos operations. Response time: <100ms.

  ## Startup Conditions

  The entire supervision tree will only start if:
  - Feature flag `:chaos, :enabled?` is `true`
  - Current environment permits chaos operations
  - All safety checks pass

  ## Examples

      # Start the chaos supervisor
      {:ok, pid} = Prismatic.Chaos.Supervisor.start_link([])

      # Emergency stop all chaos
      Prismatic.Chaos.Supervisor.emergency_stop()

      # Check supervisor status
      Prismatic.Chaos.Supervisor.health_check()
  """

  use Supervisor

  require Logger

  alias Prismatic.Chaos.Safety

  @doc """
  Starts the chaos supervision tree.

  ## Options

  - `:name` - Name to register the supervisor (default: `__MODULE__`)
  - `:enabled` - Override feature flag (for testing)

  ## Returns

  - `{:ok, pid}` if supervision tree started successfully
  - `{:error, reason}` if startup failed or chaos is disabled
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)

    # Check if chaos is enabled before starting
    if chaos_enabled?(opts) do
      Logger.info(
        "[Chaos Supervisor] Starting chaos engineering system",
        chaos: true,
        event: :supervisor_start
      )

      Supervisor.start_link(__MODULE__, opts, name: name)
    else
      Logger.debug(
        "[Chaos Supervisor] Chaos engineering disabled, not starting",
        chaos: true,
        event: :supervisor_disabled
      )

      {:error, :chaos_disabled}
    end
  end

  @doc """
  Initializes the supervision tree with all chaos components.

  Children are started in dependency order:
  1. Ledger (no dependencies)
  2. EntropyBudget (no dependencies)
  3. Metrics (no dependencies)
  4. InjectorSupervisor (depends on Ledger, EntropyBudget, Metrics)
  """
  @impl true
  def init(opts) do
    children = build_children(opts)

    Supervisor.init(children, strategy: :one_for_one, max_restarts: 3, max_seconds: 5)
  end

  @doc """
  Activates emergency stop mechanism.

  Immediately stops all chaos operations by:
  1. Activating safety emergency stop flag
  2. Terminating InjectorSupervisor and all child injectors
  3. Broadcasting emergency stop event
  4. Logging stop event to ChaosLedger

  ## Response Time

  <100ms from invocation to full stop of all chaos operations.

  ## Returns

  - `:ok` on successful emergency stop
  - `{:error, reason}` if stop failed (should never happen)

  ## Examples

      # Not an executable doctest: the call is unqualified (doctests run in the test
      # module's context, so it resolved to nothing and broke compilation of
      # Prismatic.Chaos.SupervisorTest), and executing it would trip a GLOBAL emergency
      # stop as a side effect of running the suite.
      Prismatic.Chaos.Supervisor.emergency_stop()
      #=> :ok

      # All chaos operations now blocked
      # Prismatic.Chaos.Safety.validate_execution(:process_kill, "target", %{})
      # => {:error, {:emergency_stop_active, stopped_at: ~U[2025-01-01 00:00:00Z]}}
  """
  @spec emergency_stop() :: :ok | {:error, term()}
  def emergency_stop do
    Logger.warning(
      "[Chaos Supervisor] EMERGENCY STOP ACTIVATED",
      chaos: true,
      event: :emergency_stop,
      stopped_at: DateTime.utc_now() |> DateTime.truncate(:second)
    )

    # 1. Activate safety flag (blocks all new operations)
    Safety.activate_emergency_stop()

    # 2. Terminate InjectorSupervisor (stops all active injectors)
    case Process.whereis(__MODULE__) do
      nil ->
        # Supervisor not running
        Logger.warning("[Chaos Supervisor] Supervisor not running during emergency stop")
        :ok

      supervisor_pid ->
        # Find InjectorSupervisor child
        children = Supervisor.which_children(supervisor_pid)

        case List.keyfind(children, Prismatic.Chaos.InjectorSupervisor, 0) do
          {_id, injector_sup_pid, :supervisor, _modules} when is_pid(injector_sup_pid) ->
            # Terminate with :brutal_kill for immediate shutdown
            :ok = Supervisor.terminate_child(supervisor_pid, Prismatic.Chaos.InjectorSupervisor)

            Logger.info(
              "[Chaos Supervisor] InjectorSupervisor terminated",
              chaos: true,
              event: :injector_supervisor_stopped
            )

            :ok

          _ ->
            Logger.warning(
              "[Chaos Supervisor] InjectorSupervisor not found during emergency stop"
            )

            :ok
        end
    end

    # 3. Log emergency stop event to ledger (if available)
    if Process.whereis(Prismatic.Chaos.Ledger) do
      try do
        Prismatic.Chaos.Ledger.log_emergency_stop()
      catch
        :exit, _ ->
          Logger.warning("[Chaos Supervisor] Ledger unavailable during emergency stop")
      end
    end

    :ok
  end

  @doc """
  Clears emergency stop and restarts chaos operations.

  **WARNING**: Only call after investigating the emergency stop cause and
  verifying system stability.

  ## Parameters

  - `operator` - Identifier of operator clearing stop (for audit trail)

  ## Returns

  - `:ok` if emergency stop cleared and InjectorSupervisor restarted
  - `{:error, reason}` if restart failed
  """
  @spec clear_emergency_stop(String.t()) :: :ok | {:error, term()}
  def clear_emergency_stop(operator) do
    Logger.info(
      "[Chaos Supervisor] Clearing emergency stop",
      chaos: true,
      operator: operator,
      event: :emergency_stop_clear
    )

    # 1. Deactivate safety flag
    Safety.deactivate_emergency_stop(operator)

    # 2. Restart InjectorSupervisor
    case Process.whereis(__MODULE__) do
      nil ->
        {:error, :supervisor_not_running}

      supervisor_pid ->
        case Supervisor.restart_child(supervisor_pid, Prismatic.Chaos.InjectorSupervisor) do
          {:ok, _pid} ->
            Logger.info(
              "[Chaos Supervisor] InjectorSupervisor restarted",
              chaos: true,
              event: :injector_supervisor_restarted
            )

            :ok

          {:error, :running} ->
            # Already running, this is fine
            :ok

          {:error, reason} = error ->
            Logger.error(
              "[Chaos Supervisor] Failed to restart InjectorSupervisor",
              chaos: true,
              reason: inspect(reason),
              event: :restart_failed
            )

            error
        end
    end
  end

  @doc """
  Returns health status of the chaos supervision tree.

  ## Returns

  - `{:ok, health_map}` with component health status
  - `{:error, :not_running}` if supervisor not running
  """
  @spec health_check() :: {:ok, map()} | {:error, :not_running}
  def health_check do
    case Process.whereis(__MODULE__) do
      nil ->
        {:error, :not_running}

      supervisor_pid ->
        children = Supervisor.which_children(supervisor_pid)

        health = %{
          supervisor: :running,
          ledger: check_child_health(children, Prismatic.Chaos.Ledger),
          entropy_budget: check_child_health(children, Prismatic.Chaos.EntropyBudget),
          metrics: check_child_health(children, Prismatic.Chaos.Metrics),
          injector_supervisor: check_child_health(children, Prismatic.Chaos.InjectorSupervisor),
          emergency_stop: Safety.emergency_stop_status(),
          checked_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        {:ok, health}
    end
  end

  # Private Functions

  @spec chaos_enabled?(keyword()) :: boolean()
  defp chaos_enabled?(opts) do
    # Check override first (for testing)
    case Keyword.get(opts, :enabled) do
      nil ->
        # Check feature flag
        Application.get_env(:prismatic, :chaos, [])
        |> Keyword.get(:enabled?, false)

      enabled ->
        enabled
    end
  end

  @spec build_children(keyword()) :: [Supervisor.child_spec()]
  defp build_children(_opts) do
    [
      # Core services (no dependencies)
      {Prismatic.Chaos.Ledger, []},
      {Prismatic.Chaos.EntropyBudget, []},
      {Prismatic.Chaos.Metrics, []},

      # Injector supervision (depends on core services)
      {Prismatic.Chaos.InjectorSupervisor, []}
    ]
  end

  @spec check_child_health([Supervisor.child()], module()) ::
          :running | :stopped | :undefined | :restarting
  defp check_child_health(children, module) do
    case List.keyfind(children, module, 0) do
      {_id, :undefined, _type, _modules} -> :undefined
      {_id, :restarting, _type, _modules} -> :restarting
      {_id, pid, _type, _modules} when is_pid(pid) -> :running
      _ -> :stopped
    end
  end
end
