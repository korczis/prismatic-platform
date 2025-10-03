defmodule Prismatic.OSINT.CzechLegal.Supervisor do
  @moduledoc """
  Supervisor for Czech legal OSINT agents.

  Manages lifecycle of:
  - ExecutorsAgent
  - CourtCasesAgent
  - AggregatorAgent

  Strategy: one_for_one (isolated failures)

  Each agent runs independently and failures are isolated. If one agent crashes,
  the supervisor restarts only that agent without affecting the others.

  ## Usage

      # Start the supervisor
      {:ok, pid} = Prismatic.OSINT.CzechLegal.Supervisor.start_link([])

      # Check agent health
      Prismatic.OSINT.CzechLegal.Supervisor.health_check()

  ## Supervision Tree

  ```
  CzechLegalSupervisor
  ├── ExecutorsAgent
  ├── CourtCasesAgent
  └── AggregatorAgent
  ```
  """

  use Supervisor
  require Logger

  alias Prismatic.OSINT.CzechLegal.Agents.{
    ExecutorsAgent,
    CourtCasesAgent,
    AggregatorAgent
  }

  @doc """
  Start the Czech legal OSINT agents supervisor.

  ## Options

  - Standard Supervisor options

  ## Examples

      {:ok, pid} = Prismatic.OSINT.CzechLegal.Supervisor.start_link([])
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Check health of all supervised agents.

  ## Returns

  - `{:ok, health_status}` - Map of agent health statuses
  - `{:error, reason}` - Health check failed

  ## Examples

      iex> Supervisor.health_check()
      {:ok, %{
        executors: %{status: :healthy, ...},
        court_cases: %{status: :healthy, ...},
        aggregator: %{status: :healthy, ...}
      }}
  """
  @spec health_check() :: {:ok, map()} | {:error, term()}
  def health_check do
    health_checks = %{
      executors: safe_health_check(ExecutorsAgent),
      court_cases: safe_health_check(CourtCasesAgent),
      aggregator: safe_health_check(AggregatorAgent)
    }

    overall_healthy =
      health_checks
      |> Map.values()
      |> Enum.all?(fn
        {:ok, %{status: :healthy}} -> true
        _ -> false
      end)

    status = %{
      overall_status: if(overall_healthy, do: :healthy, else: :degraded),
      agents: health_checks,
      checked_at: DateTime.utc_now()
    }

    {:ok, status}
  end

  @doc """
  List all supervised agent processes.

  ## Returns

  - List of {module, pid, type, modules} tuples

  ## Examples

      iex> Supervisor.list_agents()
      [
        {ExecutorsAgent, #PID<0.123.0>, :worker, [ExecutorsAgent]},
        ...
      ]
  """
  @spec list_agents() :: list()
  def list_agents do
    Supervisor.which_children(__MODULE__)
  end

  @doc """
  Count running agents.

  ## Examples

      iex> Supervisor.count_agents()
      3
  """
  @spec count_agents() :: non_neg_integer()
  def count_agents do
    __MODULE__
    |> Supervisor.which_children()
    |> length()
  end

  # Supervisor Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Czech Legal OSINT Supervisor")

    children = [
      # Executors Agent - enforcement proceedings
      {ExecutorsAgent, [name: ExecutorsAgent]},

      # Court Cases Agent - justice.cz searches
      {CourtCasesAgent, [name: CourtCasesAgent]},

      # Aggregator Agent - data normalization and risk scoring
      {AggregatorAgent, [name: AggregatorAgent]}
    ]

    # one_for_one strategy: if a child process terminates, only that process is restarted
    Supervisor.init(children, strategy: :one_for_one, max_restarts: 3, max_seconds: 5)
  end

  # Private Functions

  defp safe_health_check(agent_module) do
    try do
      agent_module.health_check()
    catch
      :exit, reason ->
        {:error, {:agent_not_responding, reason}}

      kind, reason ->
        {:error, {kind, reason}}
    end
  end
end
