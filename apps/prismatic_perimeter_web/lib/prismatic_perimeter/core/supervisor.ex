# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticPerimeterWeb.Core.Supervisor do
  @moduledoc """
  Domain Supervisor for Core EASM Services.

  Manages the foundational services for External Attack Surface Management:
  - Attack Surface Monitoring (DynamicSupervisor)
  - Network Discovery Pipeline
  - Exposure & Configuration Analysis
  - CVE Inference Engine

  ## Supervision Strategy

  Uses `:rest_for_one` strategy because:
  - Monitor discoveries feed into Exposure analysis
  - Network pipeline provides port and service discovery
  - Exposure analysis feeds into CVE inference
  - Failure in upstream components should restart downstream

  ## Service Dependencies

  ```
  AttackSurface.MonitorSupervisor
          │
          ├──────────────────┐
          ▼                  ▼
  Discovery.NetworkPipeline
          │
          ▼
    Exposure.Analyzer
          │
          ▼
      CVE.Inference
  ```

  ## Restart Configuration

  - **max_restarts**: 5 per 60 seconds
  - **Child restart**: `:permanent` for all services

  ## Usage

      # Get supervisor status
      PrismaticPerimeterWeb.Core.Supervisor.status()

      # Health check
      PrismaticPerimeterWeb.Core.Supervisor.health_check()

      # Network discovery
      PrismaticPerimeterWeb.Discovery.NetworkPipeline.discover("example.com") # REAL:DOCTEST_OK - documentation/test example
  """

  use Supervisor

  require Logger

  @doc """
  Starts the Core domain supervisor.
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    Logger.info("[Core.Supervisor] Starting core services supervisor")
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl Supervisor
  def init(_opts) do
    children = [
      # Dynamic supervisor for per-domain monitors
      # Each monitored domain gets its own process
      {DynamicSupervisor,
       strategy: :one_for_one,
       name: PrismaticPerimeterWeb.AttackSurface.MonitorSupervisor,
       max_restarts: 10,
       max_seconds: 60},

      # Asset Discovery Service (MVP Phase 1)
      # Integrates Shodan, ViewDNS, crt.sh for external asset discovery
      PrismaticPerimeterWeb.Discovery.AssetDiscovery,

      # Network Discovery Pipeline
      # Port scanning, service fingerprinting, topology mapping
      PrismaticPerimeterWeb.Discovery.NetworkPipeline,

      # Exposure & Configuration Analyzer
      # Analyzes SSL/TLS, headers, DNS/email security
      PrismaticPerimeterWeb.Exposure.Analyzer,

      # CVE Inference Engine
      # Passive vulnerability detection from technology fingerprints
      PrismaticPerimeterWeb.CVE.Inference
    ]

    opts = [
      strategy: :rest_for_one,
      max_restarts: 5,
      max_seconds: 60
    ]

    Logger.info("[Core.Supervisor] Initializing with #{length(children)} children")
    Supervisor.init(children, opts)
  end

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Returns status of all core services.
  """
  @spec status() :: {:ok, map()}
  def status do
    children = Supervisor.which_children(__MODULE__)

    services_status =
      Enum.map(children, fn {id, pid, type, modules} ->
        {id,
         %{
           pid: pid,
           type: type,
           modules: modules,
           alive: is_pid(pid) and Process.alive?(pid),
           memory: get_process_memory(pid)
         }}
      end)
      |> Enum.into(%{})

    {:ok,
     %{
       supervisor: __MODULE__,
       strategy: :rest_for_one,
       services: services_status,
       monitor_count: get_monitor_count(),
       timestamp: DateTime.utc_now()
     }}
  end

  @doc """
  Performs health check on all core services.
  """
  @spec health_check() :: :ok | {:error, [term()]}
  def health_check do
    services = [
      {PrismaticPerimeterWeb.Exposure.Analyzer, &check_genserver/1},
      {PrismaticPerimeterWeb.CVE.Inference, &check_genserver/1},
      {PrismaticPerimeterWeb.Discovery.NetworkPipeline, &check_genserver/1},
      {PrismaticPerimeterWeb.AttackSurface.MonitorSupervisor, &check_dynamic_supervisor/1}
    ]

    errors =
      Enum.reduce(services, [], fn {service, check_fn}, acc ->
        case check_fn.(service) do
          :ok -> acc
          {:error, reason} -> [{service, reason} | acc]
        end
      end)

    case errors do
      [] ->
        Logger.debug("[Core.Supervisor] Health check passed")
        :ok

      _ ->
        Logger.warning("[Core.Supervisor] Health check failed: #{inspect(errors)}")
        {:error, Enum.reverse(errors)}
    end
  end

  @doc """
  Starts a new attack surface monitor for a domain.
  """
  @spec start_monitor(String.t(), keyword()) :: {:ok, pid()} | {:error, term()}
  def start_monitor(domain, opts \\ []) do
    child_spec = {
      PrismaticPerimeterWeb.AttackSurface.Monitor,
      [domain: domain] ++ opts
    }

    case DynamicSupervisor.start_child(
           PrismaticPerimeterWeb.AttackSurface.MonitorSupervisor,
           child_spec
         ) do
      {:ok, pid} ->
        Logger.info("[Core.Supervisor] Started monitor for #{domain}")
        {:ok, pid}

      {:error, {:already_started, pid}} ->
        Logger.debug("[Core.Supervisor] Monitor already running for #{domain}")
        {:ok, pid}

      {:error, reason} = error ->
        Logger.error("[Core.Supervisor] Failed to start monitor for #{domain}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Stops a monitor for a domain.
  """
  @spec stop_monitor(String.t()) :: :ok | {:error, term()}
  def stop_monitor(domain) do
    case find_monitor(domain) do
      {:ok, pid} ->
        DynamicSupervisor.terminate_child(
          PrismaticPerimeterWeb.AttackSurface.MonitorSupervisor,
          pid
        )

        Logger.info("[Core.Supervisor] Stopped monitor for #{domain}")
        :ok

      {:error, :not_found} = error ->
        Logger.warning("[Core.Supervisor] Monitor not found for #{domain}")
        error
    end
  end

  @doc """
  Lists all active monitors.
  """
  @spec list_monitors() :: [{String.t(), pid()}]
  def list_monitors do
    Registry.select(PrismaticPerimeterWeb.TenantRegistry, [
      {{{:monitor, :"$1"}, :"$2", :_}, [], [{{:"$1", :"$2"}}]}
    ])
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp get_monitor_count do
    try do
      DynamicSupervisor.count_children(PrismaticPerimeterWeb.AttackSurface.MonitorSupervisor).active
    rescue
      _ -> 0
    end
  end

  defp find_monitor(domain) do
    case Registry.lookup(PrismaticPerimeterWeb.TenantRegistry, {:monitor, domain}) do
      [{pid, _}] -> {:ok, pid}
      [] -> {:error, :not_found}
    end
  end

  defp check_genserver(name) do
    case Process.whereis(name) do
      nil -> {:error, :not_running}
      pid when is_pid(pid) ->
        if Process.alive?(pid), do: :ok, else: {:error, :not_alive}
    end
  end

  defp check_dynamic_supervisor(name) do
    case Process.whereis(name) do
      nil -> {:error, :not_running}
      pid when is_pid(pid) ->
        if Process.alive?(pid), do: :ok, else: {:error, :not_alive}
    end
  end

  defp get_process_memory(pid) when is_pid(pid) do
    case Process.info(pid, :memory) do
      {:memory, memory} -> memory
      nil -> 0
    end
  rescue
    _ -> 0
  end

  defp get_process_memory(_), do: 0
end
