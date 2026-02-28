defmodule Prismatic.Mycelium.Living.Supervisor do
  @moduledoc """
  Supervisor for the Living Mycelial Intelligence subsystem.

  This supervisor manages all components of the Living Mycelial Organism,
  ensuring fault tolerance and proper initialization order for the
  self-evolving intelligence system.

  ## Supervised Children

  The supervisor starts the following processes in order:

  1. **Introspection** - Self-awareness and runtime analysis
  2. **LiveAST** - Code analysis and transformation
  3. **FormalLayer** - Lean4/Prolog verification
  4. **SelfEvolution** - Autonomous improvement engine
  5. **AgentSwarm** - Collective intelligence coordination
  6. **EvidenceIntrospection** - Evidence system monitoring
  7. **MendelIREvolution** - Genetic algorithm engine
  8. **SwarmTenantCoordinator** - Tenant-aware swarm coordination
  9. **MilestoneEvolution** - Milestone tracking intelligence
  10. **LivingIntelligence** - Supreme orchestrator for all living capabilities

  ## Supervision Strategy

  Uses `:rest_for_one` strategy - if a child crashes, all children
  started after it are terminated and restarted. This ensures
  proper initialization order is maintained.

  ## Usage

      # Start the Living subsystem
      {:ok, pid} = Prismatic.Mycelium.Living.Supervisor.start_link()

      # Check which children are running
      children = Supervisor.which_children(Prismatic.Mycelium.Living.Supervisor)
  """

  use Supervisor
  require Logger

  @doc """
  Starts the Living Mycelial Intelligence supervisor.
  """
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Returns the list of child specifications.
  """
  def child_specs do
    [
      # Core Living Intelligence modules
      {Prismatic.Mycelium.Living.Introspection, []},
      {Prismatic.Mycelium.Living.LiveAST, []},
      {Prismatic.Mycelium.Living.FormalLayer, []},
      {Prismatic.Mycelium.Living.SelfEvolution, []},
      {Prismatic.Mycelium.Living.AgentSwarm, []},

      # Extended Living modules
      {Prismatic.Mycelium.Living.EvidenceIntrospection, []},
      {Prismatic.Mycelium.Living.MendelIREvolution, []},
      {Prismatic.Mycelium.Living.SwarmTenantCoordinator, []},
      {Prismatic.Mycelium.Living.MilestoneEvolution, []},

      # Supreme Orchestrator - starts last, after all subsystems
      {Prismatic.Mycelium.Living.LivingIntelligence, []}
    ]
  end

  @impl true
  def init(opts) do
    Logger.info("Starting Living Mycelial Intelligence Supervisor")

    children =
      if Keyword.get(opts, :minimal, false) do
        # Minimal mode - only core modules
        [
          {Prismatic.Mycelium.Living.Introspection, []},
          {Prismatic.Mycelium.Living.LiveAST, []},
          {Prismatic.Mycelium.Living.SelfEvolution, []}
        ]
      else
        # Full mode - all modules
        child_specs()
      end

    Supervisor.init(children, strategy: :rest_for_one)
  end

  @doc """
  Get status of all Living subsystem components.
  """
  @spec get_status() :: map()
  def get_status do
    children = Supervisor.which_children(__MODULE__)

    statuses =
      Enum.map(children, fn {module, pid, _type, _modules} ->
        status =
          cond do
            is_pid(pid) and Process.alive?(pid) -> :running
            pid == :undefined -> :not_started
            pid == :restarting -> :restarting
            true -> :unknown
          end

        {module, %{status: status, pid: pid}}
      end)
      |> Map.new()

    %{
      supervisor: __MODULE__,
      strategy: :rest_for_one,
      children_count: length(children),
      running_count: Enum.count(statuses, fn {_, %{status: s}} -> s == :running end),
      statuses: statuses
    }
  end

  @doc """
  Restart a specific child process.
  """
  @spec restart_child(module()) :: :ok | {:error, term()}
  def restart_child(child_module) do
    case Supervisor.restart_child(__MODULE__, child_module) do
      {:ok, _pid} -> :ok
      {:ok, _pid, _info} -> :ok
      error -> error
    end
  end

  @doc """
  Get the PID of a specific child.
  """
  @spec get_child_pid(module()) :: {:ok, pid()} | {:error, :not_found}
  def get_child_pid(child_module) do
    case Enum.find(Supervisor.which_children(__MODULE__), fn {mod, _, _, _} ->
           mod == child_module
         end) do
      {_, pid, _, _} when is_pid(pid) -> {:ok, pid}
      _ -> {:error, :not_found}
    end
  end

  @doc """
  Check if the Living subsystem is healthy.
  """
  @spec healthy?() :: boolean()
  def healthy? do
    status = get_status()
    status.running_count == status.children_count
  end

  @doc """
  Get a comprehensive health report.
  """
  @spec health_report() :: map()
  def health_report do
    status = get_status()

    %{
      healthy: status.running_count == status.children_count,
      total_children: status.children_count,
      running_children: status.running_count,
      failed_children:
        status.statuses
        |> Enum.filter(fn {_, %{status: s}} -> s != :running end)
        |> Enum.map(fn {mod, _} -> mod end),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end
end
