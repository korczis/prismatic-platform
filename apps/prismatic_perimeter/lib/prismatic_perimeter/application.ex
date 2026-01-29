defmodule PrismaticPerimeter.Application do
  @moduledoc """
  OTP Application for Prismatic Perimeter EASM Platform.

  Implements a hierarchical fault-tolerant supervision tree with domain isolation,
  intelligent restart strategies, and comprehensive health monitoring.

  ## Supervision Tree Architecture

  ```
  PrismaticPerimeter.Application
  └── PrismaticPerimeter.Supervisor (:rest_for_one)
      ├── PrismaticPerimeter.Telemetry
      ├── Registry (TenantRegistry)
      │
      ├── PrismaticPerimeter.Core.Supervisor (:rest_for_one)
      │   ├── AttackSurface.MonitorSupervisor (DynamicSupervisor)
      │   ├── Exposure.Analyzer
      │   └── CVE.Inference
      │
      ├── PrismaticPerimeter.Intelligence.Supervisor (:one_for_one)
      │   ├── ThreatIntelligence.Aggregator
      │   └── Breach.Detector
      │
      ├── PrismaticPerimeter.Risk.Supervisor (:one_for_one)
      │   ├── Risk.UnifiedScorer
      │   └── Compliance.Assessor
      │
      └── PrismaticPerimeter.Operations.Supervisor (:one_for_one)
          ├── Remediation.Recommender
          └── Audit.Exporter
  ```

  ## Fault Isolation Domains

  | Domain | Strategy | Services | Rationale |
  |--------|----------|----------|-----------|
  | Core | `:rest_for_one` | Monitors, Exposure, CVE | Data flows downstream |
  | Intelligence | `:one_for_one` | Threat Intel, Breach | Independent sources |
  | Risk | `:one_for_one` | Risk Scorer, Compliance | Independent calculators |
  | Operations | `:one_for_one` | Remediation, Audit | Independent outputs |

  ## Restart Configuration

  - **Main Supervisor**: 5 restarts per 60 seconds
  - **Domain Supervisors**: 5 restarts per 60 seconds each
  - **DynamicSupervisor (Monitors)**: 10 restarts per 60 seconds

  ## Configuration

      config :prismatic_perimeter,
        # Monitoring defaults
        default_check_interval: 60,
        default_alert_threshold: :medium,

        # Discovery settings
        discovery_timeout: 60_000,
        max_concurrent_discoveries: 10,

        # Threat intelligence
        ti_feed_refresh_interval: 3600,
        ti_ioc_cache_ttl: 1800,

        # Compliance
        default_frameworks: [:nis2, :zkb]
  """

  use Application
  require Logger

  @impl true
  @spec start(atom(), list()) :: {:ok, pid()} | {:error, term()}
  def start(_type, _args) do
    Logger.info("[PrismaticPerimeter] Starting application with hierarchical supervision tree...")

    # Record supervisor start time for uptime tracking
    :application.set_env(:prismatic_perimeter, :supervisor_start_time, System.monotonic_time(:millisecond))

    case PrismaticPerimeter.Supervisor.start_link([]) do
      {:ok, pid} ->
        Logger.info("[PrismaticPerimeter] Application started successfully")
        Logger.info("[PrismaticPerimeter] Supervision tree initialized:")
        Logger.info("[PrismaticPerimeter]   - Core domain: Attack Surface, Exposure, CVE")
        Logger.info("[PrismaticPerimeter]   - Intelligence domain: Threat Intel, Breach Detection")
        Logger.info("[PrismaticPerimeter]   - Risk domain: Risk Scoring, Compliance")
        Logger.info("[PrismaticPerimeter]   - Operations domain: Remediation, Audit")
        {:ok, pid}

      {:error, reason} = error ->
        Logger.error("[PrismaticPerimeter] Failed to start: #{inspect(reason)}")
        error
    end
  end

  @impl true
  @spec stop(map() | term()) :: :ok
  def stop(_state) do
    Logger.info("[PrismaticPerimeter] Stopping application...")
    :ok
  end

  # ============================================================================
  # Health Check API
  # ============================================================================

  @doc """
  Returns comprehensive health status of all services.

  Delegates to the main supervisor for a complete health assessment
  of the entire supervision tree.

  ## Returns

      {:ok, %{
        status: :healthy | :degraded | :unhealthy,
        supervisors: %{
          core: %{status: :healthy, children: [...]},
          intelligence: %{status: :healthy, children: [...]},
          risk: %{status: :healthy, children: [...]},
          operations: %{status: :healthy, children: [...]}
        },
        metrics: %{
          total_processes: integer(),
          memory_usage_bytes: integer(),
          uptime_seconds: integer()
        },
        timestamp: DateTime.t()
      }}

  ## Examples

      {:ok, health} = PrismaticPerimeter.Application.health_check()
      health.status
      # => :healthy
  """
  @spec health_check() :: {:ok, map()} | {:error, term()}
  def health_check do
    PrismaticPerimeter.Supervisor.health()
  end

  @doc """
  Returns quick health status of all services (legacy format).

  Provides backward-compatible health check format for existing consumers.

  ## Returns

      {:ok, %{
        healthy: boolean(),
        services: %{
          core: :healthy | :down,
          intelligence: :healthy | :down,
          risk: :healthy | :down,
          operations: :healthy | :down
        },
        timestamp: DateTime.t()
      }}
  """
  @spec quick_health_check() :: {:ok, map()}
  def quick_health_check do
    checks = %{
      core: check_supervisor(PrismaticPerimeter.Core.Supervisor),
      intelligence: check_supervisor(PrismaticPerimeter.Intelligence.Supervisor),
      risk: check_supervisor(PrismaticPerimeter.Risk.Supervisor),
      operations: check_supervisor(PrismaticPerimeter.Operations.Supervisor),
      monitor_supervisor: check_supervisor(PrismaticPerimeter.AttackSurface.MonitorSupervisor),
      threat_intelligence: check_genserver(PrismaticPerimeter.ThreatIntelligence.Aggregator),
      compliance: check_genserver(PrismaticPerimeter.Compliance.Assessor),
      risk_scorer: check_genserver(PrismaticPerimeter.Risk.UnifiedScorer),
      exposure_analyzer: check_genserver(PrismaticPerimeter.Exposure.Analyzer),
      cve_inference: check_genserver(PrismaticPerimeter.CVE.Inference),
      breach_detector: check_genserver(PrismaticPerimeter.Breach.Detector),
      remediation_recommender: check_genserver(PrismaticPerimeter.Remediation.Recommender),
      audit_exporter: check_genserver(PrismaticPerimeter.Audit.Exporter)
    }

    all_healthy = Enum.all?(checks, fn {_k, v} -> v == :healthy end)

    status = %{
      healthy: all_healthy,
      services: checks,
      timestamp: DateTime.utc_now()
    }

    {:ok, status}
  end

  @doc """
  Returns detailed health check including individual monitor status.
  """
  @spec detailed_health_check() :: {:ok, map()} | {:error, term()}
  def detailed_health_check do
    {:ok, base_health} = health_check()

    monitor_details =
      try do
        monitors = PrismaticPerimeter.AttackSurface.Monitor.list_monitors()

        Enum.map(monitors, fn %{id: id, domain: domain, health: health} ->
          case PrismaticPerimeter.AttackSurface.Monitor.health_check(id) do
            {:ok, details} -> Map.merge(details, %{domain: domain})
            {:error, reason} -> %{id: id, domain: domain, health: health, error: reason}
          end
        end)
      rescue
        _ -> []
      end

    {:ok, Map.put(base_health, :monitor_details, monitor_details)}
  end

  @doc """
  Returns health status for a specific domain.

  ## Parameters

  - `domain` - One of `:core`, `:intelligence`, `:risk`, `:operations`

  ## Examples

      {:ok, status} = PrismaticPerimeter.Application.domain_status(:intelligence)
  """
  @spec domain_status(atom()) :: {:ok, map()} | {:error, term()}
  def domain_status(domain) do
    PrismaticPerimeter.Supervisor.domain_status(domain)
  end

  @doc """
  Restarts a specific domain supervisor.

  Use with caution - this will restart all services in the domain.

  ## Parameters

  - `domain` - One of `:core`, `:intelligence`, `:risk`, `:operations`

  ## Examples

      :ok = PrismaticPerimeter.Application.restart_domain(:intelligence)
  """
  @spec restart_domain(atom()) :: :ok | {:error, term()}
  def restart_domain(domain) do
    PrismaticPerimeter.Supervisor.restart_domain(domain)
  end

  @doc """
  Returns process counts per domain.

  ## Returns

      %{
        monitors: integer(),
        total_registry: integer()
      }
  """
  @spec process_counts() :: map()
  def process_counts do
    PrismaticPerimeter.Supervisor.process_counts()
  end

  @doc """
  Lists all active attack surface monitors.

  ## Returns

      [{domain :: String.t(), pid :: pid()}]
  """
  @spec list_monitors() :: [{String.t(), pid()}]
  def list_monitors do
    PrismaticPerimeter.Supervisor.list_monitors()
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp check_supervisor(name) do
    case Process.whereis(name) do
      nil -> :down
      pid when is_pid(pid) ->
        if Process.alive?(pid), do: :healthy, else: :down
    end
  end

  defp check_genserver(name) do
    case Process.whereis(name) do
      nil -> :down
      pid when is_pid(pid) ->
        if Process.alive?(pid), do: :healthy, else: :down
    end
  end
end
