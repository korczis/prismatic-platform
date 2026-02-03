defmodule PrismaticPerimeterWeb.Intelligence.Supervisor do
  @moduledoc """
  Domain Supervisor for Intelligence Services.

  Manages threat intelligence and breach detection services:
  - Threat Intelligence Aggregator (multi-source TI correlation)
  - Breach Detector (GDPR-compliant breach detection)

  ## Supervision Strategy

  Uses `:one_for_one` strategy because:
  - Intelligence services are independent
  - Threat intel and breach detection don't depend on each other
  - Failure in one shouldn't affect the other

  ## Service Architecture

  ```
  Intelligence.Supervisor (:one_for_one)
  ├── ThreatIntelligence.Aggregator
  │   └── Queries: VirusTotal, Shodan, AlienVault OTX, ThreatFox,
  │               URLhaus, Pulsedive, GreyNoise, AbuseIPDB
  │
  └── Breach.Detector
      └── Privacy-preserving breach lookup (GDPR compliant)
  ```

  ## Usage

      # Get supervisor status
      PrismaticPerimeterWeb.Intelligence.Supervisor.status()

      # Health check
      PrismaticPerimeterWeb.Intelligence.Supervisor.health_check()
  """

  use Supervisor

  require Logger

  @doc """
  Starts the Intelligence domain supervisor.
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    Logger.info("[Intelligence.Supervisor] Starting intelligence services supervisor")
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl Supervisor
  def init(_opts) do
    children = [
      # Threat Intelligence Aggregator
      # Multi-source threat correlation with time-aware analysis
      PrismaticPerimeterWeb.ThreatIntelligence.Aggregator,

      # Breach Detector
      # Privacy-preserving breach and credential exposure detection
      PrismaticPerimeterWeb.Breach.Detector
    ]

    opts = [
      strategy: :one_for_one,
      max_restarts: 5,
      max_seconds: 60
    ]

    Logger.info("[Intelligence.Supervisor] Initializing with #{length(children)} children")
    Supervisor.init(children, opts)
  end

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Returns status of all intelligence services.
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
  Performs health check on all intelligence services.
  """
  @spec health_check() :: :ok | {:error, [term()]}
  def health_check do
    services = [
      PrismaticPerimeterWeb.ThreatIntelligence.Aggregator,
      PrismaticPerimeterWeb.Breach.Detector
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
        Logger.debug("[Intelligence.Supervisor] Health check passed")
        :ok

      _ ->
        Logger.warning("[Intelligence.Supervisor] Health check failed: #{inspect(errors)}")
        {:error, Enum.reverse(errors)}
    end
  end

  @doc """
  Gets threat intelligence feed status.
  """
  @spec feed_status() :: {:ok, map()} | {:error, term()}
  def feed_status do
    PrismaticPerimeterWeb.ThreatIntelligence.Aggregator.feed_status()
  end

  @doc """
  Triggers a refresh of all threat intelligence feeds.
  """
  @spec refresh_feeds() :: :ok
  def refresh_feeds do
    PrismaticPerimeterWeb.ThreatIntelligence.Aggregator.refresh_feeds()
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
