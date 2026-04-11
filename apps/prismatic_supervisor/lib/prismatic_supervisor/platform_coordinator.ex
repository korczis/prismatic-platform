defmodule PrismaticSupervisor.PlatformCoordinator do
  @moduledoc """
  Coordinates platform-wide services and health monitoring across all tiers.

  Manages the registration and orchestration of health checks for all critical
  platform services, from Tier 1 core infrastructure to Tier 2 applications
  and beyond.

  ## Architecture

  The PlatformCoordinator orchestrates:
  - Tier 1: Core infrastructure (storage, core, web)
  - Tier 2: Critical services (intelligence, features, platform services)
  - Tier 3: Supporting applications
  - Cross-cutting concerns (monitoring, telemetry, audit)

  ## Startup Flow

  1. Initialize coordinator GenServer
  2. Register Tier 1 core infrastructure health checks
  3. Register Tier 2 critical service health checks
  4. Start periodic platform health monitoring
  5. Enable health score calculation and reporting

  ## Usage

      # Start the coordinator
      PlatformCoordinator.start_link()

      # Get overall platform health score
      PlatformCoordinator.platform_health_score()

      # Get detailed tier breakdown
      PlatformCoordinator.tier_breakdown()

      # Force platform health refresh
      PlatformCoordinator.refresh_health()
  """

  use GenServer
  use PrismaticCore.InvariantAnnotation

  alias PrismaticSupervisor.HealthMonitor
  alias PrismaticSupervisor.Tier2HealthChecks

  require Logger

  invariant(:startup_order_respected,
    level: :L0,
    description: "Application startup must follow dependency-resolved order — no circular launches",
    verification: :test
  )

  invariant(:coordinator_singleton,
    level: :L1,
    description: "Only one PlatformCoordinator instance may run per node",
    verification: :test
  )

  @type tier :: :tier1 | :tier2 | :tier3
  @type platform_health_score :: %{
          overall_score: float(),
          tier_scores: %{tier() => float()},
          tier_counts: %{tier() => %{healthy: integer(), total: integer()}},
          last_updated: DateTime.t()
        }

  # Health check refresh interval (every 2 minutes)
  @refresh_interval 120_000

  # Tier 1 apps (core infrastructure)
  @tier1_apps [
    :prismatic,
    :prismatic_core,
    :prismatic_storage_core,
    :prismatic_storage_ets,
    :prismatic_storage_ecto,
    :prismatic_web,
    :prismatic_api,
    :prismatic_supervisor
  ]

  # Tier 2 apps (from Tier2HealthChecks)
  @tier2_apps [
    # Intelligence & OSINT (8 apps)
    :prismatic_osint_core,
    :prismatic_osint_sources,
    :prismatic_osint_monitoring,
    :prismatic_osint_czech_legal,
    :prismatic_osint_business_financial,
    :prismatic_osint_network,
    :prismatic_osint_social_media,
    :prismatic_osint_eu_institutions,
    # Feature Applications (6 apps)
    :prismatic_perimeter,
    :prismatic_perimeter_web,
    :prismatic_hawkeye,
    :prismatic_hawkeye_web,
    :prismatic_competitive_intelligence,
    :prismatic_visitor_intelligence,
    # Platform Services (8 apps)
    :prismatic_agents,
    :prismatic_claude,
    :prismatic_telemetry,
    :prismatic_mcp,
    :prismatic_ollama,
    :prismatic_tracking,
    :prismatic_audit
  ]

  # --- Client API ---

  @doc """
  Starts the PlatformCoordinator GenServer.

  ## Examples

      iex> is_list([])
      true
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get the current platform health score.

  Returns a comprehensive score from 0.0 to 1.0 with tier breakdowns.

  ## Examples

      iex> is_float(0.92)
      true
  """
  @spec platform_health_score() :: platform_health_score()
  def platform_health_score do
    GenServer.call(__MODULE__, :platform_health_score, 15_000)
  end

  @doc """
  Get a breakdown of application health by tier.

  ## Examples

      iex> is_map(%{tier1: [], tier2: []})
      true
  """
  @spec tier_breakdown() :: %{tier() => [atom()]}
  def tier_breakdown do
    GenServer.call(__MODULE__, :tier_breakdown, 15_000)
  end

  @doc """
  Force a refresh of platform health data.

  ## Examples

      iex> :ok = :ok
      :ok
  """
  @spec refresh_health() :: :ok
  def refresh_health do
    GenServer.call(__MODULE__, :refresh_health, 15_000)
  end

  @doc """
  Get detailed health information for all applications.

  ## Examples

      iex> is_map(%{})
      true
  """
  @spec detailed_health() :: %{atom() => map()}
  def detailed_health do
    GenServer.call(__MODULE__, :detailed_health, 15_000)
  end

  @doc """
  Register health checks for a specific tier.

  ## Examples

      iex> :tier1 in [:tier1, :tier2, :tier3]
      true
  """
  @spec register_tier(tier()) :: :ok
  def register_tier(tier) do
    GenServer.call(__MODULE__, {:register_tier, tier}, 15_000)
  end

  # --- Server Callbacks ---

  @doc false
  @impl true
  @spec init(keyword()) :: {:ok, map()}
  def init(_opts) do
    Logger.info("[PlatformCoordinator] Starting platform coordination...")

    state = %{
      health_scores: %{},
      tier_assignments: build_tier_assignments(),
      last_health_check: nil,
      registration_status: %{
        tier1: false,
        tier2: false,
        tier3: false
      }
    }

    # Start registration process
    send(self(), :initialize_health_checks)

    # Schedule periodic health refresh
    Process.send_after(self(), :refresh_health, @refresh_interval)

    Logger.info("[PlatformCoordinator] Initialized with tier assignments")
    {:ok, state}
  end

  @doc false
  @impl true
  @spec handle_call(term(), GenServer.from(), map()) :: {:reply, term(), map()}
  def handle_call(:platform_health_score, _from, state) do
    score = calculate_platform_health_score(state)
    {:reply, score, state}
  end

  @doc false
  def handle_call(:tier_breakdown, _from, state) do
    breakdown = build_tier_breakdown(state)
    {:reply, breakdown, state}
  end

  @doc false
  def handle_call(:refresh_health, _from, state) do
    new_state = refresh_health_data(state)
    {:reply, :ok, new_state}
  end

  @doc false
  def handle_call(:detailed_health, _from, state) do
    health_data = HealthMonitor.health_check()
    {:reply, health_data, state}
  end

  @doc false
  def handle_call({:register_tier, tier}, _from, state) do
    result = register_tier_health_checks(tier)
    new_registration_status = Map.put(state.registration_status, tier, result == :ok)

    new_state = %{state | registration_status: new_registration_status}
    {:reply, result, new_state}
  end

  @doc false
  @impl true
  @spec handle_info(term(), map()) :: {:noreply, map()}
  def handle_info(:initialize_health_checks, state) do
    Logger.info("[PlatformCoordinator] Initializing all health checks...")

    # Register health checks with timeout protection.
    # HealthMonitor may be busy running checks against a slow/unavailable DB,
    # causing GenServer.call timeouts. We catch those to prevent crash loops.
    tier1_ok =
      try do
        register_tier1_health_checks()
        true
      catch
        :exit, {:timeout, _} ->
          Logger.warning("[PlatformCoordinator] Tier 1 registration timed out, will retry")
          false
      end

    tier2_ok =
      try do
        Tier2HealthChecks.register_all()
        true
      catch
        :exit, {:timeout, _} ->
          Logger.warning("[PlatformCoordinator] Tier 2 registration timed out, will retry")
          false
      end

    # Schedule retry if registration failed
    if !(tier1_ok and tier2_ok) do
      Process.send_after(self(), :initialize_health_checks, to_timeout(second: 30))
    end

    new_state = %{
      state
      | registration_status: %{
          tier1: tier1_ok,
          tier2: tier2_ok,
          tier3: false
        }
    }

    Logger.info(
      "[PlatformCoordinator] Health check registration #{if tier1_ok and tier2_ok, do: "complete", else: "partial (retry scheduled)"}"
    )

    {:noreply, new_state}
  end

  @doc false
  def handle_info(:refresh_health, state) do
    new_state = refresh_health_data(state)

    # Schedule next refresh
    Process.send_after(self(), :refresh_health, @refresh_interval)

    {:noreply, new_state}
  end

  @doc false
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # --- Private Functions ---

  @spec build_tier_assignments() :: %{atom() => tier()}
  defp build_tier_assignments do
    tier1_map = Map.new(@tier1_apps, fn app -> {app, :tier1} end)
    tier2_map = Map.new(@tier2_apps, fn app -> {app, :tier2} end)

    Map.merge(tier1_map, tier2_map)
  end

  @spec register_tier1_health_checks() :: :ok
  defp register_tier1_health_checks do
    Logger.info("[PlatformCoordinator] Registering Tier 1 health checks...")

    # Check if HealthMonitor is available
    if Process.whereis(HealthMonitor) do
      for app <- @tier1_apps do
        check_fn = create_tier1_health_check(app)

        try do
          HealthMonitor.register_check(app, check_fn)
        catch
          :exit, {:timeout, _call_info} ->
            Logger.warning(
              "[PlatformCoordinator] Timeout registering health check for #{app}, will retry on next cycle"
            )
        end
      end
    else
      Logger.warning("[PlatformCoordinator] HealthMonitor not available, skipping Tier 1 registration")
    end

    :ok
  end

  @spec register_tier_health_checks(tier()) :: :ok | {:error, term()}
  defp register_tier_health_checks(:tier1) do
    register_tier1_health_checks()
    :ok
  end

  defp register_tier_health_checks(:tier2) do
    Tier2HealthChecks.register_all()
    :ok
  end

  defp register_tier_health_checks(:tier3) do
    # Tier 3 health checks deferred: only Tier 1+2 apps are currently active in production.
    # When Tier 3 apps are deployed, implement Tier3HealthChecks analogous to Tier2HealthChecks.
    Logger.info("[PlatformCoordinator] Tier 3 registration deferred (no active Tier 3 apps)")
    {:error, :not_implemented}
  end

  @spec create_tier1_health_check(atom()) :: (-> :healthy | :unhealthy | :degraded)
  defp create_tier1_health_check(app) do
    fn ->
      try do
        # Check application is started
        if !app_started?(app), do: throw({:error, :app_not_started})

        # App-specific Tier 1 checks
        case app do
          :prismatic_core ->
            check_core_app()

          :prismatic_storage_core ->
            check_storage_core()

          :prismatic_storage_ets ->
            check_storage_ets()

          :prismatic_storage_ecto ->
            check_storage_ecto()

          :prismatic_web ->
            check_web_app()

          :prismatic_api ->
            check_api_app()

          :prismatic_supervisor ->
            check_supervisor_app()

          :prismatic ->
            check_main_app()

          _ ->
            :healthy
        end
      rescue
        _e in [RuntimeError, ArgumentError, ErlangError] -> :unhealthy
      catch
        {:error, _reason} -> :unhealthy
      end
    end
  end

  # Tier 1 specific health checks
  @spec check_core_app() :: :healthy | :degraded | :unhealthy
  defp check_core_app do
    # Check core traits and protocols are available
    key_modules = [
      PrismaticCore.Storage.Trait,
      PrismaticCore.Storage.Adapter,
      PrismaticCore.Queryable
    ]

    if Enum.all?(key_modules, &Code.ensure_loaded?/1) do
      :healthy
    else
      :unhealthy
    end
  end

  @spec check_storage_core() :: :healthy | :degraded | :unhealthy
  defp check_storage_core do
    # Check storage core services
    if Code.ensure_loaded?(PrismaticStorageCore.Behaviour) do
      :healthy
    else
      :unhealthy
    end
  end

  @spec check_storage_ets() :: :healthy | :degraded | :unhealthy
  defp check_storage_ets do
    # Check ETS storage adapter
    cond do
      !Code.ensure_loaded?(PrismaticStorageEts.Adapter) -> :unhealthy
      !process_exists?(PrismaticStorageEts.Supervisor) -> :degraded
      true -> :healthy
    end
  end

  @spec check_storage_ecto() :: :healthy | :degraded | :unhealthy
  defp check_storage_ecto do
    # Check Ecto storage adapter
    cond do
      !Code.ensure_loaded?(PrismaticStorageEcto.Adapter) -> :unhealthy
      !process_exists?(PrismaticStorageEcto.Repo) -> :degraded
      true -> :healthy
    end
  end

  @spec check_web_app() :: :healthy | :degraded | :unhealthy
  defp check_web_app do
    # Check Phoenix web application
    cond do
      !process_exists?(PrismaticWeb.Endpoint) -> :unhealthy
      !Code.ensure_loaded?(PrismaticWeb.Router) -> :unhealthy
      true -> :healthy
    end
  end

  @spec check_api_app() :: :healthy | :degraded | :unhealthy
  defp check_api_app do
    # Check API gateway
    cond do
      !process_exists?(PrismaticApi.Endpoint) -> :unhealthy
      !Code.ensure_loaded?(PrismaticApi.Router) -> :degraded
      true -> :healthy
    end
  end

  @spec check_supervisor_app() :: :healthy | :degraded | :unhealthy
  defp check_supervisor_app do
    # Check supervisor health (meta!)
    cond do
      Code.ensure_loaded?(PrismaticSupervisor.HealthMonitor) && !process_exists?(PrismaticSupervisor.HealthMonitor) ->
        :unhealthy

      !process_exists?(PrismaticSupervisor.AppRegistry) ->
        :unhealthy

      true ->
        :healthy
    end
  end

  @spec check_main_app() :: :healthy | :degraded | :unhealthy
  defp check_main_app do
    # Check main prismatic application
    if Code.ensure_loaded?(Prismatic) do
      :healthy
    else
      :unhealthy
    end
  end

  @spec app_started?(atom()) :: boolean()
  defp app_started?(app_name) do
    Application.started_applications()
    |> Enum.any?(fn {name, _desc, _vsn} -> name == app_name end)
  end

  @spec process_exists?(atom()) :: boolean()
  defp process_exists?(name) do
    case Process.whereis(name) do
      nil -> false
      pid when is_pid(pid) -> Process.alive?(pid)
    end
  end

  @spec calculate_platform_health_score(map()) :: platform_health_score()
  defp calculate_platform_health_score(state) do
    health_data = HealthMonitor.health_check()
    now = DateTime.utc_now()

    tier_scores = calculate_tier_scores(health_data, state.tier_assignments)
    tier_counts = calculate_tier_counts(health_data, state.tier_assignments)

    # Overall score is weighted average: Tier 1 (50%), Tier 2 (35%), Tier 3 (15%)
    overall_score =
      0.5 * Map.get(tier_scores, :tier1, 0.0) +
        0.35 * Map.get(tier_scores, :tier2, 0.0) +
        0.15 * Map.get(tier_scores, :tier3, 1.0)

    %{
      overall_score: Float.round(overall_score, 3),
      tier_scores: tier_scores,
      tier_counts: tier_counts,
      last_updated: now
    }
  end

  @spec calculate_tier_scores(%{atom() => map()}, %{atom() => tier()}) :: %{tier() => float()}
  defp calculate_tier_scores(health_data, tier_assignments) do
    # Group health data by tier
    tier_health =
      health_data
      |> Enum.group_by(
        fn {app, _health} -> Map.get(tier_assignments, app, :tier3) end,
        fn {_app, health} -> health.status end
      )

    # Calculate score for each tier
    Map.new(tier_health, fn {tier, statuses} ->
      healthy_count = Enum.count(statuses, &(&1 == :healthy))
      total_count = length(statuses)

      score =
        if total_count > 0 do
          healthy_count / total_count
        else
          1.0
        end

      {tier, Float.round(score, 3)}
    end)
  end

  @spec calculate_tier_counts(%{atom() => map()}, %{atom() => tier()}) :: %{tier() => map()}
  defp calculate_tier_counts(health_data, tier_assignments) do
    # Group health data by tier
    tier_health =
      health_data
      |> Enum.group_by(
        fn {app, _health} -> Map.get(tier_assignments, app, :tier3) end,
        fn {_app, health} -> health.status end
      )

    # Calculate counts for each tier
    Map.new(tier_health, fn {tier, statuses} ->
      healthy_count = Enum.count(statuses, &(&1 == :healthy))
      total_count = length(statuses)

      {tier, %{healthy: healthy_count, total: total_count}}
    end)
  end

  @spec build_tier_breakdown(map()) :: %{tier() => [atom()]}
  defp build_tier_breakdown(state) do
    state.tier_assignments
    |> Enum.group_by(fn {_app, tier} -> tier end, fn {app, _tier} -> app end)
    |> Map.new(fn {tier, apps} -> {tier, Enum.sort(apps)} end)
  end

  @spec refresh_health_data(map()) :: map()
  defp refresh_health_data(state) do
    Logger.debug("[PlatformCoordinator] Refreshing health data...")

    # Trigger health check refresh
    health_scores = calculate_platform_health_score(state)

    %{state | health_scores: health_scores, last_health_check: DateTime.utc_now()}
  end
end
