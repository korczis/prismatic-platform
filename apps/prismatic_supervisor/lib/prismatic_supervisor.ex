defmodule PrismaticSupervisor do
  @moduledoc """
  Compositional supervision system for the Prismatic Platform umbrella.

  Provides dependency-aware startup, domain-based grouping, health monitoring,
  and pluggable registry backends for 90+ umbrella applications.

  ## Architecture

      PrismaticSupervisor (Facade)
      ├── AppRegistry (GenServer + ETS backend)
      │   └── Registry.Behaviour -> Registry.ETS | Registry.Horde
      ├── DomainSupervisor (GenServer)
      │   └── Domain.{core,storage,web,...} (Supervisors)
      ├── HealthMonitor (GenServer, periodic checks)
      ├── DependencyResolver (pure functions, topological sort)
      └── AutoDiscovery (pure functions, app scanning)

  ## Quick Start

      # Get platform status
      PrismaticSupervisor.status()

      # List all domains
      PrismaticSupervisor.list_domains()

      # Check platform health
      PrismaticSupervisor.health()

      # Get a specific domain
      PrismaticSupervisor.get_domain(:storage)

  ## Configuration

      config :prismatic_supervisor,
        registry_backend: PrismaticSupervisor.Registry.ETS,
        health_check_interval: 30_000,
        apps_directory: "apps"
  """

  alias PrismaticSupervisor.AppRegistry
  alias PrismaticSupervisor.AutoDiscovery
  alias PrismaticSupervisor.DependencyResolver
  alias PrismaticSupervisor.DomainSupervisor
  alias PrismaticSupervisor.HealthMonitor
  alias PrismaticSupervisor.PlatformCoordinator

  @typedoc "Platform status summary"
  @type platform_status :: %{
          apps_registered: non_neg_integer(),
          domains: [{AutoDiscovery.domain(), :running | :stopped}],
          health_summary: map(),
          started_at: DateTime.t() | nil
        }

  @doc """
  Start the PrismaticSupervisor application.

  This is called automatically by the OTP application but can be
  invoked manually for testing or reinitialization.
  """
  @spec start() :: {:ok, pid()} | {:error, term()}
  def start do
    Application.ensure_all_started(:prismatic_supervisor)
  end

  @doc """
  Get a comprehensive status of the platform supervision system.

  Returns registered app count, domain statuses, and health summary.

  ## Examples

      iex> PrismaticSupervisor.status()
      %{
        apps_registered: 92,
        domains: [core: :running, storage: :running, ...],
        health_summary: %{total: 92, healthy: 90, ...},
        started_at: ~U[2026-02-10 10:00:00Z]
      }
  """
  @spec status() :: platform_status()
  def status do
    %{
      apps_registered: AppRegistry.count(),
      domains: DomainSupervisor.list_domains(),
      health_summary: HealthMonitor.summary(),
      started_at: DateTime.utc_now()
    }
  end

  @doc """
  Run a full platform health check.

  Triggers health checks on all registered applications and returns
  the results grouped by status.

  ## Examples

      iex> PrismaticSupervisor.health()
      %{healthy: [...], unhealthy: [...], degraded: [...]}
  """
  @spec health() :: %{
          healthy: [atom()],
          unhealthy: [atom()],
          degraded: [atom()],
          unknown: [atom()],
          summary: map()
        }
  def health do
    check_results = HealthMonitor.health_check()

    grouped =
      check_results
      |> Enum.group_by(fn {_app, health} -> health.status end, fn {app, _health} -> app end)

    %{
      healthy: Map.get(grouped, :healthy, []) |> Enum.sort(),
      unhealthy: Map.get(grouped, :unhealthy, []) |> Enum.sort(),
      degraded: Map.get(grouped, :degraded, []) |> Enum.sort(),
      unknown: Map.get(grouped, :unknown, []) |> Enum.sort(),
      summary: HealthMonitor.summary()
    }
  end

  @doc """
  List all known domains with their status.

  ## Examples

      iex> PrismaticSupervisor.list_domains()
      [core: :stopped, storage: :stopped, ...]
  """
  @spec list_domains() :: [{AutoDiscovery.domain(), :running | :stopped}]
  def list_domains do
    DomainSupervisor.list_domains()
  end

  @doc """
  Get detailed information about a specific domain.

  ## Examples

      iex> PrismaticSupervisor.get_domain(:storage)
      {:ok, %{name: :storage, status: :running, apps: [...]}}
  """
  @spec get_domain(AutoDiscovery.domain()) :: {:ok, map()} | {:error, :not_found}
  def get_domain(domain) do
    DomainSupervisor.domain_status(domain)
  end

  @doc """
  Discover all umbrella applications and their classifications.

  ## Examples

      iex> {:ok, apps} = PrismaticSupervisor.discover()
      iex> length(apps)
      92
  """
  @spec discover() :: {:ok, [AutoDiscovery.app_info()]}
  def discover do
    AutoDiscovery.discover()
  end

  @doc """
  Compute the startup order for all umbrella applications.

  Returns apps in topological order where all dependencies of an app
  appear before it in the list.
  """
  @spec startup_order() :: {:ok, [atom()]} | {:error, term()}
  def startup_order do
    case DependencyResolver.resolve() do
      {:ok, graph} -> DependencyResolver.startup_order(graph)
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Detect dependency cycles in the umbrella graph.
  """
  @spec detect_cycles() :: :no_cycles | {:cycles, [[atom()]]}
  def detect_cycles do
    case DependencyResolver.resolve() do
      {:ok, graph} -> DependencyResolver.detect_cycles(graph)
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Register an application in the platform registry.

  ## Examples

      iex> PrismaticSupervisor.register_app(:my_app, %{domain: :platform})
      :ok
  """
  @spec register_app(atom(), map()) :: :ok | {:error, term()}
  def register_app(app_name, metadata \\ %{}) do
    AppRegistry.register(app_name, metadata)
  end

  @doc """
  Look up a registered application.
  """
  @spec lookup_app(atom()) :: {:ok, map()} | {:error, :not_found}
  def lookup_app(app_name) do
    AppRegistry.lookup(app_name)
  end

  @doc """
  Get a summary of domain membership counts.

  ## Examples

      iex> PrismaticSupervisor.domain_summary()
      [{:ai, 8}, {:core, 6}, {:intelligence, 10}, ...]
  """
  @spec domain_summary() :: [{AutoDiscovery.domain(), non_neg_integer()}]
  def domain_summary do
    AutoDiscovery.domain_summary()
  end

  @doc """
  Get the overall platform health score.

  Returns a comprehensive score from 0.0 to 1.0 with tier breakdowns,
  including Tier 1 (core infrastructure) and Tier 2 (critical services).

  ## Examples

      iex> PrismaticSupervisor.platform_health_score()
      %{
        overall_score: 0.95,
        tier_scores: %{tier1: 1.0, tier2: 0.91, tier3: 1.0},
        tier_counts: %{tier1: %{healthy: 8, total: 8}, tier2: %{healthy: 20, total: 22}},
        last_updated: ~U[2026-02-26 10:30:00Z]
      }
  """
  @spec platform_health_score() :: PlatformCoordinator.platform_health_score()
  def platform_health_score do
    PlatformCoordinator.platform_health_score()
  end

  @doc """
  Get a breakdown of applications by tier.

  ## Examples

      iex> PrismaticSupervisor.tier_breakdown()
      %{
        tier1: [:prismatic, :prismatic_core, :prismatic_web, ...],
        tier2: [:prismatic_osint_core, :prismatic_perimeter, ...]
      }
  """
  @spec tier_breakdown() :: %{PlatformCoordinator.tier() => [atom()]}
  def tier_breakdown do
    PlatformCoordinator.tier_breakdown()
  end

  @doc """
  Force a refresh of platform health data.

  Triggers an immediate health check across all tiers.
  """
  @spec refresh_health() :: :ok
  def refresh_health do
    PlatformCoordinator.refresh_health()
  end

  @doc """
  Get detailed health information for all applications.

  Returns the same data as health/0 but with additional platform coordination details.
  """
  @spec detailed_health() :: %{atom() => map()}
  def detailed_health do
    PlatformCoordinator.detailed_health()
  end
end
