defmodule PrismaticPerimeterWeb.Risk.Supervisor do
  @moduledoc """
  Domain Supervisor for Risk Assessment Services.

  Manages risk calculation and compliance assessment services:
  - Unified Risk Scorer (multi-factor risk calculation)
  - Compliance Assessor (NIS2, ZKB framework assessment)

  ## Supervision Strategy

  Uses `:one_for_one` strategy because:
  - Risk scorer and compliance assessor are independent calculators
  - Both consume data from Core and Intelligence services
  - Failure in one shouldn't affect the other

  ## Service Architecture

  ```
  Risk.Supervisor (:one_for_one)
  ├── Risk.UnifiedScorer
  │   ├── Network Security Factor (20%)
  │   ├── Application Security Factor (20%)
  │   ├── Patching Cadence Factor (15%)
  │   ├── DNS/Email Security Factor (10%)
  │   ├── Threat Intelligence Factor (15%)
  │   ├── Compliance Factor (10%)
  │   └── Cloud Security Factor (10%)
  │
  └── Compliance.Assessor
      ├── NIS2 Directive (EU 2022/2555)
      └── ZKB 264/2025 Sb. (Czech Cybersecurity)
  ```

  ## Risk Grading Scale

  | Grade | Score Range | Risk Level |
  |-------|-------------|------------|
  | A | <= 0.10 | Minimal |
  | B | <= 0.25 | Low |
  | C | <= 0.45 | Medium |
  | D | <= 0.65 | High |
  | F | > 0.65 | Critical |

  ## Usage

      # Get supervisor status
      PrismaticPerimeterWeb.Risk.Supervisor.status()

      # Health check
      PrismaticPerimeterWeb.Risk.Supervisor.health_check()
  """

  use Supervisor

  require Logger

  @doc """
  Starts the Risk domain supervisor.
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    Logger.info("[Risk.Supervisor] Starting risk assessment services supervisor")
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl Supervisor
  def init(_opts) do
    children = [
      # Unified Risk Scorer
      # Multi-factor risk calculation with evidence chains
      PrismaticPerimeterWeb.Risk.UnifiedScorer,

      # Compliance Assessor
      # NIS2 and ZKB compliance framework assessment
      PrismaticPerimeterWeb.Compliance.Assessor
    ]

    opts = [
      strategy: :one_for_one,
      max_restarts: 5,
      max_seconds: 60
    ]

    Logger.info("[Risk.Supervisor] Initializing with #{length(children)} children")
    Supervisor.init(children, opts)
  end

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Returns status of all risk assessment services.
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
  Performs health check on all risk assessment services.
  """
  @spec health_check() :: :ok | {:error, [term()]}
  def health_check do
    services = [
      PrismaticPerimeterWeb.Risk.UnifiedScorer,
      PrismaticPerimeterWeb.Compliance.Assessor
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
        Logger.debug("[Risk.Supervisor] Health check passed")
        :ok

      _ ->
        Logger.warning("[Risk.Supervisor] Health check failed: #{inspect(errors)}")
        {:error, Enum.reverse(errors)}
    end
  end

  @doc """
  Lists supported compliance frameworks.
  """
  @spec supported_frameworks() :: {:ok, [atom()]}
  def supported_frameworks do
    PrismaticPerimeterWeb.Compliance.Assessor.list_frameworks()
  end

  @doc """
  Gets risk trend for a domain.
  """
  @spec get_risk_trend(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def get_risk_trend(domain, opts \\ []) do
    PrismaticPerimeterWeb.Risk.UnifiedScorer.get_trend(domain, opts)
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
