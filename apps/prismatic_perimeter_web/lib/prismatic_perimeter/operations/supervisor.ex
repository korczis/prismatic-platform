defmodule PrismaticPerimeterWeb.Operations.Supervisor do
  @moduledoc """
  Domain Supervisor for Operational Services.

  Manages remediation and audit services:
  - Remediation Recommender (deterministic remediation guidance)
  - Audit Exporter (audit trail and compliance reporting)

  ## Supervision Strategy

  Uses `:one_for_one` strategy because:
  - Remediation and audit are independent operational services
  - Both consume data from Core, Intelligence, and Risk services
  - Failure in one shouldn't affect the other

  ## Service Architecture

  ```
  Operations.Supervisor (:one_for_one)
  ├── Remediation.Recommender
  │   ├── SSL Upgrade recommendations
  │   ├── Security Headers recommendations
  │   ├── DNSSEC recommendations
  │   ├── CVE Patch recommendations
  │   └── Breach Response recommendations
  │
  └── Audit.Exporter
      ├── JSON export
      ├── CSV export
      ├── SHA3-256 integrity verification
      └── Deterministic replay support
  ```

  ## Recommendation Templates

  | Template | Category | Effort | Compliance |
  |----------|----------|--------|------------|
  | SSL Upgrade | Network Security | Medium | NIS2, ZKB |
  | Missing Headers | App Security | Low | NIS2, ZKB |
  | DNSSEC Enable | DNS Security | Medium | NIS2, ZKB |
  | CVE Patch | Vuln Management | High | NIS2, ZKB |
  | Breach Response | Incident Response | Medium | NIS2, ZKB |

  ## Usage

      # Get supervisor status
      PrismaticPerimeterWeb.Operations.Supervisor.status()

      # Health check
      PrismaticPerimeterWeb.Operations.Supervisor.health_check()
  """

  use Supervisor

  require Logger

  @doc """
  Starts the Operations domain supervisor.
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    Logger.info("[Operations.Supervisor] Starting operational services supervisor")
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl Supervisor
  def init(_opts) do
    children = [
      # Remediation Recommender
      # Deterministic remediation guidance with compliance alignment
      PrismaticPerimeterWeb.Remediation.Recommender,

      # Audit Exporter
      # Audit trail export with integrity verification
      PrismaticPerimeterWeb.Audit.Exporter
    ]

    opts = [
      strategy: :one_for_one,
      max_restarts: 5,
      max_seconds: 60
    ]

    Logger.info("[Operations.Supervisor] Initializing with #{length(children)} children")
    Supervisor.init(children, opts)
  end

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Returns status of all operational services.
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
           memory: get_process_memory(pid),
           message_queue_len: get_message_queue_length(pid)
         }}
      end)
      |> Enum.into(%{})

    {:ok,
     %{
       supervisor: __MODULE__,
       strategy: :one_for_one,
       services: services_status,
       timestamp: DateTime.utc_now()
     }}
  end

  @doc """
  Performs health check on all operational services.
  """
  @spec health_check() :: :ok | {:error, [term()]}
  def health_check do
    services = [
      PrismaticPerimeterWeb.Remediation.Recommender,
      PrismaticPerimeterWeb.Audit.Exporter
    ]

    errors =
      Enum.reduce(services, [], fn service, acc ->
        case check_service(service) do
          :ok -> acc
          {:error, reason} -> [{service, reason} | acc]
        end
      end)

    case errors do
      [] ->
        Logger.debug("[Operations.Supervisor] Health check passed")
        :ok

      _ ->
        Logger.warning("[Operations.Supervisor] Health check failed: #{inspect(errors)}")
        {:error, Enum.reverse(errors)}
    end
  end

  @doc """
  Lists available remediation rules.
  """
  @spec list_remediation_rules() :: [map()]
  def list_remediation_rules do
    PrismaticPerimeterWeb.Remediation.Recommender.list_rules()
  end

  @doc """
  Gets exporter status including export count and uptime.
  """
  @spec exporter_status() :: map()
  def exporter_status do
    PrismaticPerimeterWeb.Audit.Exporter.status()
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp check_service(name) do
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

  defp get_message_queue_length(pid) when is_pid(pid) do
    case Process.info(pid, :message_queue_len) do
      {:message_queue_len, len} -> len
      nil -> 0
    end
  rescue
    _ -> 0
  end

  defp get_message_queue_length(_), do: 0
end
