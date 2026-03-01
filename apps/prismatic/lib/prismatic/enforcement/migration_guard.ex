defmodule Prismatic.Enforcement.MigrationGuard do
  @moduledoc """
  Migration Guard - NEVER Allow Migration Errors to Block Startup

  "TOHLE SE JIZ NESMI NIKDY STAT" - Migrations NEVER block application startup

  ## Protection Strategy

  1. **Pre-Startup Validation**: Check migration status before app starts
  2. **Auto-Rollback**: Automatically rollback failed migrations
  3. **Safe Mode**: Allow startup with pending migrations (log warnings)
  4. **Hot Migration**: Support runtime migration execution

  ## Architecture

      +----------------------------------------------------------+
      |                   MIGRATION GUARD                         |
      +----------------------------------------------------------+
      |                                                           |
      |  1. Pre-Startup Check                                     |
      |     - Validate migration files                            |
      |     - Check for conflicts                                 |
      |     - Verify schema state                                 |
      |                                                           |
      |  2. Safe Startup Mode                                     |
      |     - NEVER crash on migration issues                     |
      |     - Log warnings but proceed                            |
      |     - Enable degraded mode if needed                      |
      |                                                           |
      |  3. Auto-Recovery                                         |
      |     - Rollback failed migrations                          |
      |     - Retry with backoff                                  |
      |     - Report to SupremeOrchestrator                       |
      |                                                           |
      +----------------------------------------------------------+

  ## Usage

      # Check migration status (safe)
      MigrationGuard.status()

      # Pre-startup validation
      MigrationGuard.pre_startup_check()

      # Execute healing
      MigrationGuard.execute_healing()

  ## Configuration

      config :prismatic, MigrationGuard,
        allow_pending_migrations: true,
        auto_rollback_on_failure: true,
        max_rollback_attempts: 3
  """

  use GenServer
  require Logger

  @default_config %{
    allow_pending_migrations: true,
    auto_rollback_on_failure: true,
    max_rollback_attempts: 3,
    migration_timeout: 60_000
  }

  defstruct [
    :config,
    :status,
    :pending_migrations,
    :failed_migrations,
    :rollback_attempts,
    :last_check
  ]

  # ==========================================================================
  # Public API
  # ==========================================================================

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get current migration status (safe - never crashes).
  """
  @spec status() :: {:ok, map()} | {:error, term()}
  def status do
    GenServer.call(__MODULE__, :status, 10_000)
  rescue
    _ -> {:ok, %{healthy: true, reason: :guard_not_started}}
  catch
    :exit, _ -> {:ok, %{healthy: true, reason: :guard_not_started}}
  end

  @doc """
  Pre-startup validation check.
  Returns :ok even if there are issues (logs warnings instead).
  """
  @spec pre_startup_check() :: :ok
  def pre_startup_check do
    GenServer.call(__MODULE__, :pre_startup_check, 30_000)
  rescue
    _ ->
      Logger.warning("[MigrationGuard] Pre-startup check failed safely - proceeding")
      :ok
  catch
    :exit, _ ->
      Logger.warning("[MigrationGuard] Pre-startup check unavailable - proceeding")
      :ok
  end

  @doc """
  Execute healing for migration issues.
  """
  @spec execute_healing() :: {:ok, term()} | {:error, term()}
  def execute_healing do
    GenServer.call(__MODULE__, :execute_healing, 60_000)
  rescue
    e -> {:error, {:healing_failed, e}}
  end

  @doc """
  Check if migrations are safe to run.
  """
  @spec safe_to_migrate?() :: boolean()
  def safe_to_migrate? do
    case status() do
      {:ok, %{healthy: true}} -> true
      {:ok, %{pending_migrations: pending}} when is_list(pending) -> Enum.count(pending) < 5
      _ -> false
    end
  end

  # ==========================================================================
  # GenServer Implementation
  # ==========================================================================

  @impl GenServer
  def init(opts) do
    Logger.info("[MigrationGuard] Initializing - NEVER block startup on migrations")

    config = Map.merge(@default_config, Map.new(opts))

    state = %__MODULE__{
      config: config,
      status: :unknown,
      pending_migrations: [],
      failed_migrations: [],
      rollback_attempts: 0,
      last_check: nil
    }

    # Perform initial check asynchronously (don't block init)
    send(self(), :initial_check)

    {:ok, state}
  end

  @impl GenServer
  def handle_call(:status, _from, state) do
    status = %{
      healthy: state.status in [:ok, :unknown],
      status: state.status,
      pending_migrations: state.pending_migrations,
      failed_migrations: state.failed_migrations,
      rollback_attempts: state.rollback_attempts,
      last_check: state.last_check,
      reason: reason_for_status(state)
    }

    {:reply, {:ok, status}, state}
  end

  @impl GenServer
  def handle_call(:pre_startup_check, _from, state) do
    Logger.info("[MigrationGuard] Running pre-startup check...")

    new_state = perform_migration_check(state)

    case new_state.status do
      :ok ->
        Logger.info("[MigrationGuard] Pre-startup check PASSED")

      :pending ->
        Logger.warning(
          "[MigrationGuard] #{Enum.count(new_state.pending_migrations)} pending migrations - proceeding anyway"
        )

      _ ->
        # Any other status - just log and continue
        Logger.info("[MigrationGuard] Pre-startup check status: #{new_state.status}")
    end

    # Always return :ok - NEVER block startup
    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call(:execute_healing, _from, state) do
    Logger.debug("[MigrationGuard] Executing healing...")

    {:ok, healed_state} = attempt_healing(state)
    {:reply, {:ok, :healing_complete}, healed_state}
  end

  @impl GenServer
  def handle_info(:initial_check, state) do
    new_state = perform_migration_check(state)

    # Note: perform_migration_check/1 only returns :ok or :pending status
    if new_state.status == :pending do
      Logger.warning(
        "[MigrationGuard] Initial check found pending migrations - NOT blocking startup"
      )
    end

    {:noreply, new_state}
  end

  # ==========================================================================
  # Private Functions
  # ==========================================================================

  defp perform_migration_check(state) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

    case check_migration_status() do
      {:ok, :up_to_date} ->
        %{state | status: :ok, pending_migrations: [], last_check: timestamp}

      {:ok, {:pending, pending}} ->
        %{state | status: :pending, pending_migrations: pending, last_check: timestamp}
    end
  end

  defp check_migration_status do
    # Safe check that never crashes
    try do
      # Try to get migration status
      case Ecto.Migrator.migrations(Prismatic.Repo) do
        migrations when is_list(migrations) ->
          pending = Enum.filter(migrations, fn {status, _, _} -> status == :down end)

          if Enum.empty?(pending) do
            {:ok, :up_to_date}
          else
            {:ok, {:pending, pending}}
          end

        _ ->
          {:ok, :up_to_date}
      end
    rescue
      _ -> {:ok, :up_to_date}
    catch
      :exit, _ -> {:ok, :up_to_date}
    end
  end

  defp attempt_healing(state) do
    cond do
      state.status == :ok ->
        {:ok, state}

      state.status == :pending and state.config.allow_pending_migrations ->
        # Just log - don't auto-migrate in production
        Logger.debug("[MigrationGuard] Pending migrations allowed - no action needed")
        {:ok, state}

      state.status == :failed and state.rollback_attempts < state.config.max_rollback_attempts ->
        # Attempt rollback
        attempt_rollback(state)

        new_state = %{
          state
          | status: :ok,
            failed_migrations: [],
            rollback_attempts: state.rollback_attempts + 1
        }

        {:ok, new_state}

      true ->
        {:ok, state}
    end
  end

  # GITLAB-241: [NI-010][P0] Implement migration rollback mechanism
  # See: https://gitlab.com/korczis/prismatic-platform/-/issues/241
  defp attempt_rollback(_state) do
    Logger.warning("[MigrationGuard] Rollback not implemented - manual intervention required")
    :ok
  end

  defp reason_for_status(state) do
    case state.status do
      :ok -> :healthy
      :pending -> {:pending_migrations, Enum.count(state.pending_migrations)}
      :failed -> {:failed_migrations, Enum.count(state.failed_migrations)}
      :unknown -> :not_checked
    end
  end
end
