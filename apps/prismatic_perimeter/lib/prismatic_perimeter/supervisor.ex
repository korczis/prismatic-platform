defmodule PrismaticPerimeter.Supervisor do
  @moduledoc """
  Main Supervisor for Prismatic Perimeter EASM Platform.

  Implements a hierarchical fault-tolerant supervision tree with domain isolation,
  intelligent restart strategies, and comprehensive health monitoring.

  ## Supervision Tree Architecture

  ```
  PrismaticPerimeter.Supervisor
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

  ## Supervision Strategies

  | Supervisor | Strategy | Rationale |
  |------------|----------|-----------|
  | Main | `:rest_for_one` | Domain supervisors have ordered dependencies |
  | Core | `:rest_for_one` | Attack surface feeds into analysis |
  | Intelligence | `:one_for_one` | Independent intelligence sources |
  | Risk | `:one_for_one` | Independent risk calculators |
  | Operations | `:one_for_one` | Independent operational services |

  ## Restart Policies

  - **max_restarts**: 5 per domain supervisor
  - **max_seconds**: 60 seconds
  - **Child restart**: `:permanent` for all GenServers

  ## Health Monitoring

  The supervisor provides comprehensive health monitoring:
  - Per-supervisor health checks
  - Child process status
  - Memory usage tracking
  - Message queue monitoring

  ## Usage

      # Started automatically by Application
      children = [PrismaticPerimeter.Supervisor]

      # Health check
      {:ok, health} = PrismaticPerimeter.Supervisor.health()

      # Get domain supervisor status
      {:ok, status} = PrismaticPerimeter.Supervisor.domain_status(:intelligence)
  """

  use Supervisor

  require Logger

  @doc """
  Starts the main Perimeter supervisor.
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    Logger.info("[PrismaticPerimeter.Supervisor] Starting main supervisor")
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl Supervisor
  def init(_opts) do
    children = [
      # ============================================================
      # FOUNDATION LAYER
      # ============================================================

      # Telemetry - Must start first for metrics collection
      PrismaticPerimeter.Telemetry,

      # Registry for tenant contexts and process discovery
      {Registry, keys: :unique, name: PrismaticPerimeter.TenantRegistry},

      # ============================================================
      # PDF GENERATION INFRASTRUCTURE
      # ============================================================

      # ChromicPDF is started by prismatic_perimeter_web to avoid singleton conflicts
      # Do NOT start it here - it's managed by the web application
      # {ChromicPDF, chromic_pdf_opts()},

      # ============================================================
      # DOMAIN SUPERVISORS (ordered by dependency)
      # ============================================================

      # 1. Core Services - Attack Surface Monitoring, Exposure Analysis
      #    Foundation for all other services
      {PrismaticPerimeter.Core.Supervisor, []},

      # 2. Intelligence Services - Threat Intel, Breach Detection
      #    Depends on core for asset data
      {PrismaticPerimeter.Intelligence.Supervisor, []},

      # 3. Risk Services - Risk Scoring, Compliance Assessment
      #    Depends on core and intelligence
      {PrismaticPerimeter.Risk.Supervisor, []},

      # 4. Operations Services - Remediation, Audit
      #    Depends on all above for operational context
      {PrismaticPerimeter.Operations.Supervisor, []}
    ]

    # :rest_for_one ensures that when a domain supervisor fails,
    # all downstream supervisors are restarted in order
    opts = [
      strategy: :rest_for_one,
      max_restarts: 5,
      max_seconds: 60,
      name: __MODULE__
    ]

    Logger.info("[PrismaticPerimeter.Supervisor] Initializing with #{length(children)} children")
    Supervisor.init(children, opts)
  end

  # ============================================================================
  # Health Monitoring API
  # ============================================================================

  @doc """
  Returns comprehensive health status of the entire supervision tree.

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
  """
  @spec health() :: {:ok, map()} | {:error, term()}
  def health do
    supervisors = %{
      core: get_supervisor_health(PrismaticPerimeter.Core.Supervisor),
      intelligence: get_supervisor_health(PrismaticPerimeter.Intelligence.Supervisor),
      risk: get_supervisor_health(PrismaticPerimeter.Risk.Supervisor),
      operations: get_supervisor_health(PrismaticPerimeter.Operations.Supervisor)
    }

    overall_status = calculate_overall_status(supervisors)

    status = %{
      status: overall_status,
      supervisors: supervisors,
      metrics: collect_metrics(),
      timestamp: DateTime.utc_now()
    }

    {:ok, status}
  rescue
    # ZERO:BARE_RESCUE_OK - defensive top-level boundary; get_supervisor_health/1,
    # get_process_memory/1 and get_message_queue_length/1 already guard their own
    # Process.info ArgumentError paths, and Supervisor calls fail via :exit (not
    # rescue-catchable) — no other concrete raise path identified here.
    e ->
      Logger.error("[PrismaticPerimeter.Supervisor] Health check failed: #{inspect(e)}")
      {:error, {:health_check_failed, Exception.message(e)}}
  end

  @doc """
  Returns health status for a specific domain supervisor.

  ## Parameters

  - `domain` - One of `:core`, `:intelligence`, `:risk`, `:operations`

  ## Examples

      {:ok, status} = PrismaticPerimeter.Supervisor.domain_status(:intelligence)
  """
  @spec domain_status(atom()) :: {:ok, map()} | {:error, term()}
  def domain_status(domain) when domain in [:core, :intelligence, :risk, :operations] do
    supervisor_module = domain_to_supervisor(domain)
    {:ok, get_supervisor_health(supervisor_module)}
  rescue
    # ZERO:BARE_RESCUE_OK - domain_to_supervisor/1 and get_supervisor_health/1
    # have no known raise path (see health/0 above); kept as defensive boundary.
    e ->
      {:error, {:domain_status_failed, Exception.message(e)}}
  end

  def domain_status(domain) do
    {:error, {:invalid_domain, domain}}
  end

  @doc """
  Restarts a specific domain supervisor.

  ## Parameters

  - `domain` - One of `:core`, `:intelligence`, `:risk`, `:operations`

  ## Examples

      :ok = PrismaticPerimeter.Supervisor.restart_domain(:intelligence)
  """
  @spec restart_domain(atom()) :: :ok | {:error, term()}
  def restart_domain(domain) when domain in [:core, :intelligence, :risk, :operations] do
    supervisor_module = domain_to_supervisor(domain)

    Logger.warning("[PrismaticPerimeter.Supervisor] Restarting domain: #{domain}")

    case Supervisor.terminate_child(__MODULE__, supervisor_module) do
      :ok ->
        case Supervisor.restart_child(__MODULE__, supervisor_module) do
          {:ok, _pid} ->
            Logger.info("[PrismaticPerimeter.Supervisor] Domain #{domain} restarted successfully")
            :ok

          {:error, reason} ->
            Logger.error("[PrismaticPerimeter.Supervisor] Failed to restart #{domain}: #{inspect(reason)}")
            {:error, {:restart_failed, reason}}
        end

      {:error, reason} ->
        Logger.error("[PrismaticPerimeter.Supervisor] Failed to terminate #{domain}: #{inspect(reason)}")
        {:error, {:terminate_failed, reason}}
    end
  end

  def restart_domain(domain) do
    {:error, {:invalid_domain, domain}}
  end

  @doc """
  Lists all active monitor processes.
  """
  @spec list_monitors() :: [{String.t(), pid()}]
  def list_monitors do
    Registry.select(PrismaticPerimeter.TenantRegistry, [
      {{{:monitor, :"$1"}, :"$2", :_}, [], [{{:"$1", :"$2"}}]}
    ])
  end

  @doc """
  Gets the count of active processes per domain.
  """
  @spec process_counts() :: map()
  def process_counts do
    %{
      monitors: count_dynamic_children(PrismaticPerimeter.AttackSurface.MonitorSupervisor),
      total_registry: Registry.count(PrismaticPerimeter.TenantRegistry)
    }
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp domain_to_supervisor(:core), do: PrismaticPerimeter.Core.Supervisor
  defp domain_to_supervisor(:intelligence), do: PrismaticPerimeter.Intelligence.Supervisor
  defp domain_to_supervisor(:risk), do: PrismaticPerimeter.Risk.Supervisor
  defp domain_to_supervisor(:operations), do: PrismaticPerimeter.Operations.Supervisor

  defp get_supervisor_health(supervisor_module) do
    case Process.whereis(supervisor_module) do
      nil ->
        %{status: :down, children: [], error: :not_found}

      pid when is_pid(pid) ->
        if Process.alive?(pid) do
          children = get_children_status(supervisor_module)
          all_healthy = Enum.all?(children, fn c -> c.status == :running end)

          %{
            status: if(all_healthy, do: :healthy, else: :degraded),
            pid: pid,
            children: children,
            memory: get_process_memory(pid),
            message_queue_len: get_message_queue_length(pid)
          }
        else
          %{status: :down, children: [], error: :not_alive}
        end
    end
  end

  defp get_children_status(supervisor_module) do
    supervisor_module
    |> Supervisor.which_children()
    |> Enum.map(fn {id, pid, type, modules} ->
      status =
        cond do
          pid == :undefined -> :restarting
          pid == :restarting -> :restarting
          is_pid(pid) and Process.alive?(pid) -> :running
          true -> :down
        end

      %{
        id: id,
        pid: pid,
        type: type,
        modules: modules,
        status: status,
        memory: if(is_pid(pid), do: get_process_memory(pid), else: 0),
        message_queue_len: if(is_pid(pid), do: get_message_queue_length(pid), else: 0)
      }
    end)
  rescue
    # ZERO:BARE_RESCUE_OK - Supervisor.which_children/1 failures on a dead/absent
    # supervisor surface as an :exit signal, not a rescue-able exception; kept
    # as a defensive catch-all for any other unexpected error in the mapping.
    _ -> []
  end

  defp calculate_overall_status(supervisors) do
    statuses =
      supervisors
      |> Map.values()
      |> Enum.map(& &1.status)

    cond do
      Enum.all?(statuses, &(&1 == :healthy)) -> :healthy
      Enum.any?(statuses, &(&1 == :down)) -> :unhealthy
      true -> :degraded
    end
  end

  defp collect_metrics do
    main_pid = Process.whereis(__MODULE__)

    %{
      total_processes: count_total_processes(),
      memory_usage_bytes: get_total_memory_usage(),
      uptime_seconds: get_supervisor_uptime(main_pid)
    }
  end

  defp count_total_processes do
    # Count all processes under this supervision tree
    # Domain supervisors
    base_count = 4

    dynamic_count = count_dynamic_children(PrismaticPerimeter.AttackSurface.MonitorSupervisor)

    # Each domain supervisor has its fixed children
    core_children = safe_children_count(PrismaticPerimeter.Core.Supervisor)
    intel_children = safe_children_count(PrismaticPerimeter.Intelligence.Supervisor)
    risk_children = safe_children_count(PrismaticPerimeter.Risk.Supervisor)
    ops_children = safe_children_count(PrismaticPerimeter.Operations.Supervisor)

    base_count + dynamic_count + core_children + intel_children + risk_children + ops_children
  end

  defp safe_children_count(supervisor) do
    case Process.whereis(supervisor) do
      nil ->
        0

      _pid ->
        try do
          length(Supervisor.which_children(supervisor))
        rescue
          # ZERO:BARE_RESCUE_OK - Supervisor.which_children/1 fails via :exit
          # (not rescue-able) when the supervisor is dead; defensive fallback.
          _ -> 0
        end
    end
  end

  defp count_dynamic_children(supervisor) do
    case Process.whereis(supervisor) do
      nil ->
        0

      _pid ->
        try do
          DynamicSupervisor.count_children(supervisor).active
        rescue
          # ZERO:BARE_RESCUE_OK - DynamicSupervisor.count_children/1 fails via
          # :exit (not rescue-able) when the supervisor is dead; defensive fallback.
          _ -> 0
        end
    end
  end

  defp get_total_memory_usage do
    supervisors = [
      __MODULE__,
      PrismaticPerimeter.Core.Supervisor,
      PrismaticPerimeter.Intelligence.Supervisor,
      PrismaticPerimeter.Risk.Supervisor,
      PrismaticPerimeter.Operations.Supervisor
    ]

    Enum.reduce(supervisors, 0, fn sup, acc ->
      case Process.whereis(sup) do
        nil -> acc
        pid -> acc + get_process_memory(pid)
      end
    end)
  end

  defp get_process_memory(pid) when is_pid(pid) do
    case Process.info(pid, :memory) do
      {:memory, memory} -> memory
      nil -> 0
    end

    # Process.info/2 raises ArgumentError (erlang:process_info/2 badarg) for
    # a non-local pid.
  rescue
    _ in [ArgumentError] -> 0
  end

  defp get_process_memory(_), do: 0

  defp get_message_queue_length(pid) when is_pid(pid) do
    case Process.info(pid, :message_queue_len) do
      {:message_queue_len, len} -> len
      nil -> 0
    end

    # Process.info/2 raises ArgumentError (erlang:process_info/2 badarg) for
    # a non-local pid.
  rescue
    _ in [ArgumentError] -> 0
  end

  defp get_message_queue_length(_), do: 0

  defp get_supervisor_uptime(nil), do: 0

  defp get_supervisor_uptime(pid) when is_pid(pid) do
    case :application.get_env(:prismatic_perimeter, :supervisor_start_time) do
      {:ok, start_time} ->
        div(System.monotonic_time(:millisecond) - start_time, 1000)

      :undefined ->
        start_time = System.monotonic_time(:millisecond)
        :application.set_env(:prismatic_perimeter, :supervisor_start_time, start_time)
        0
    end
  rescue
    # ZERO:BARE_RESCUE_OK - :application.get_env/2 and :application.set_env/3
    # do not raise for the literal atom key used here; no concrete raise path
    # identified, kept as a defensive boundary.
    _ -> 0
  end
end
